-- MOBI cover extraction: synthetic books built byte by byte, plus (when present)
-- the owner's real books in fixtures/private/Books, which never enter git.
return function(t)
    local mobi = require("wrapped/core/mobi")

    local function be16(v) return string.char(math.floor(v / 256) % 256, v % 256) end
    local function be32(v)
        return string.char(math.floor(v / 16777216) % 256, math.floor(v / 65536) % 256,
            math.floor(v / 256) % 256, v % 256)
    end

    -- A JPEG header with just enough structure for image_size(), padded to `bytes`.
    local function jpeg(w, h, bytes)
        local s = "\255\216" .. "\255\224" .. be16(16) .. "JFIF\0" .. string.rep("\0", 9)
            .. "\255\192" .. be16(17) .. "\8" .. be16(h) .. be16(w) .. "\3" .. string.rep("\0", 9)
        return s .. string.rep("\0", math.max(0, (bytes or 8000) - #s))
    end

    -- Builds a MOBI file. opts: text (string), images (list of bytes), exth (map type ->
    -- u32, string, or list of strings for repeated records), compression (1 or 2).
    -- Text is plain ASCII, which PalmDOC encodes as itself.
    local function build(opts)
        local text = opts.text or "<html><body>no images</body></html>"
        local exth = ""
        local exth_count = 0
        local types = {}
        for typ in pairs(opts.exth or {}) do types[#types + 1] = typ end
        table.sort(types)
        for _, typ in ipairs(types) do
            local value = opts.exth[typ]
            local values = type(value) == "table" and value or { value }
            for _, v in ipairs(values) do
                if type(v) == "string" then
                    exth = exth .. be32(typ) .. be32(8 + #v) .. v
                else
                    exth = exth .. be32(typ) .. be32(12) .. be32(v)
                end
                exth_count = exth_count + 1
            end
        end
        local header_len = 232
        local mobi_hdr = {}
        for i = 1, header_len do mobi_hdr[i] = "\0" end
        local function put(off, s) for k = 1, #s do mobi_hdr[off + k - 16] = s:sub(k, k) end end
        put(16, "MOBI"); put(20, be32(header_len)); put(36, be32(6))
        put(108, be32(2))                                     -- first image = record 2
        put(128, be32(exth_count > 0 and 0x40 or 0))
        local r0 = be16(opts.compression or 2) .. be16(0) .. be32(#text) .. be16(1) .. be16(4096)
            .. be16(0) .. be16(0) .. table.concat(mobi_hdr)
        if exth_count > 0 then r0 = r0 .. "EXTH" .. be32(12 + #exth) .. be32(exth_count) .. exth end
        local records = { r0, text }
        for _, img in ipairs(opts.images or {}) do records[#records + 1] = img end
        local n = #records
        local offset = 78 + n * 8 + 2
        local list = {}
        for i, r in ipairs(records) do list[i] = be32(offset) .. be32(i - 1); offset = offset + #r end
        local hdr = "book" .. string.rep("\0", 56) .. "BOOKMOBI" .. string.rep("\0", 8) .. be16(n)
        assert(#hdr == 78)
        return hdr .. table.concat(list) .. "\0\0" .. table.concat(records)
    end

    -- A file handle over a string (seek/read only), so tests need no temp files.
    local function handle(data)
        local pos = 0
        return {
            seek = function(_, whence, off)
                if whence == "end" then pos = #data elseif whence == "set" then pos = off or 0 end
                return pos
            end,
            read = function(_, n)
                local s = data:sub(pos + 1, pos + n); pos = pos + #s
                return s ~= "" and s or nil
            end,
        }
    end

    local COVER = jpeg(600, 900)
    local LOGO = jpeg(230, 83)
    local MAP = jpeg(657, 1000)

    t.test("mobi: image kind and size", function()
        t.eq(mobi.image_kind(COVER), "jpeg")
        t.eq({ mobi.image_size(COVER) }, { 600, 900 })
        local png = "\137PNG\r\n\26\n" .. be32(13) .. "IHDR" .. be32(320) .. be32(480)
        t.eq({ mobi.image_kind(png), mobi.image_size(png) }, { "png", 320, 480 })
        local gif = "GIF89a" .. string.char(0x2C, 0x01, 0x90, 0x01)  -- 300 x 400, little-endian
        t.eq({ mobi.image_size(gif) }, { 300, 400 })
        t.eq(mobi.image_kind("hello"), nil)
    end)

    t.test("mobi: plausible cover shape", function()
        t.ok(mobi.plausible(COVER), "2:3 portrait")
        t.ok(not mobi.plausible(LOGO), "landscape logo")
        t.ok(not mobi.plausible(jpeg(512, 512)), "square")
        t.ok(not mobi.plausible(jpeg(90, 140)), "too small")
        t.ok(not mobi.plausible(jpeg(600, 900, 1800)), "tiny file = blank spacer")
        t.ok(not mobi.plausible(jpeg(300, 900)), "bookmark-thin strip")
    end)

    t.test("mobi: PalmDOC decompression", function()
        -- "abcd", back-reference (distance 4, length 4), space+'A', 2 literal bytes "xy"
        local src = "abcd" .. string.char(0x80, 0x21) .. string.char(0xC1) .. string.char(2) .. "xy"
        t.eq(mobi.palmdoc(src), "abcdabcd Axy")
        -- overlapping copy: "ab" then distance 2 length 5 -> "ababababa"
        t.eq(mobi.palmdoc("ab" .. string.char(0x80, 0x12)), "abababa")
        t.eq(mobi.palmdoc("plain <html>"), "plain <html>")
    end)

    t.test("mobi: strip trailing entries", function()
        -- flags 3 = multibyte entry (bit 0) + one trailing entry (bit 1)
        t.eq(mobi.strip_trailing("hello" .. "Z\1" .. "QQ\131", 3), "hello")
        t.eq(mobi.strip_trailing("hello", 0), "hello")
    end)

    t.test("mobi: image references in reading order", function()
        local s = '<img recindex="00003"><img src="kindle:embed:000A?mime=image/jpg"><img recindex="00001">'
        t.eq(mobi.image_refs(s), { 3, 10, 1 })
        t.eq(mobi.image_refs(s, 10), { 10, 1 })
    end)

    t.test("mobi: EXTH 201 cover wins", function()
        local data = build({ exth = { [201] = 1 }, images = { MAP, COVER },
            text = '<img recindex="00001">' })
        local bytes, kind, how = mobi.cover_from_handle(handle(data))
        t.eq({ #bytes, kind, how }, { #COVER, "jpeg", "exth_cover" })
    end)

    t.test("mobi: EXTH 202 thumbnail when no 201", function()
        local thumb = jpeg(200, 300)
        local _, _, how = mobi.cover_from_handle(handle(build({ exth = { [202] = 1 }, images = { MAP, thumb } })))
        t.eq(how, "exth_thumb")
    end)

    t.test("mobi: guide cover reference", function()
        -- The map is shown before filepos 100; the guide points past it to the cover.
        local text = '<html><head><guide><reference type="cover" title="Cover" filepos=0000000120 /></guide></head>'
            .. '<img recindex="00001">'
        text = text .. string.rep(" ", 120 - #text) .. '<img recindex="00002"><img recindex="00001">'
        local bytes, _, how = mobi.cover_from_handle(handle(build({ text = text, images = { MAP, COVER } })))
        t.eq({ #bytes, how }, { #COVER, "guide_cover" })
    end)

    t.test("mobi: first image in the text (the Calibre cover page)", function()
        -- The map is the first image *record*; the cover is the first image *shown*.
        local text = '<html><body><p><img recindex="00002"></p><p><img recindex="00001"></p>'
        local bytes, _, how = mobi.cover_from_handle(handle(build({ text = text, images = { MAP, COVER } })))
        t.eq({ #bytes, how }, { #COVER, "first_text_image" })
        local _, _, how1 = mobi.cover_from_handle(handle(build({ text = text, images = { MAP, COVER }, compression = 1 })))
        t.eq(how1, "first_text_image", "uncompressed text too")
    end)

    t.test("mobi: a logo first means no cover, not a wrong cover", function()
        local text = '<img recindex="00001"><img recindex="00002">'
        local bytes, why = mobi.cover_from_handle(handle(build({ text = text, images = { LOGO, COVER } })))
        t.eq({ bytes, why }, { nil, "first image is not cover-like" })
    end)

    t.test("mobi: metadata reads EXTH 100 (authors, repeatable) and 503 (title)", function()
        local data = build({ exth = { [100] = { "William Strunk Jr.", "E. B. White" }, [503] = "The Elements of Style",
                                      [201] = 0 }, images = { COVER } })
        local meta = mobi.metadata_from_handle(handle(data))
        t.eq(meta.title, "The Elements of Style")
        t.eq(meta.authors, "William Strunk Jr.\nE. B. White")   -- KOReader's multi-author form
        t.eq(mobi.metadata_from_handle(handle(build({ images = { COVER } }))).authors, nil)
        t.eq(mobi.metadata_from_handle(handle("not a mobi")), nil)
    end)

    t.test("mobi: not a MOBI, truncated, no images", function()
        t.eq({ mobi.cover_from_handle(handle("hello")) }, { nil, "too short" })
        t.eq({ mobi.cover_from_handle(handle(string.rep("x", 100))) }, { nil, "not a MOBI file" })
        local bytes, why = mobi.cover_from_handle(handle(build({ images = {} })))
        t.eq({ bytes, why }, { nil, "no cover image" })
        local _, why2 = mobi.cover("/nonexistent/book.mobi")
        t.eq(why2, "cannot open")
    end)

    -- The owner's books: skipped when the private folder is absent (public clones, CI).
    local function list_books()
        local p = io.popen('find "' .. t.root .. '/fixtures/private/Books" -name "*.mobi" 2>/dev/null')
        if not p then return {} end
        local books = {}
        for line in p:lines() do books[#books + 1] = line end
        p:close()
        return books
    end

    t.test("mobi: private books give real, cover-shaped images (skipped if absent)", function()
        local books = list_books()
        if #books == 0 then return end
        local found = 0
        for _, path in ipairs(books) do
            local bytes, kind = mobi.cover(path)
            if bytes then
                found = found + 1
                local w, h = mobi.image_size(bytes)
                t.ok(kind and w and h >= 300 and h > w, path .. ": cover-shaped image")
            end
        end
        t.ok(found >= 1, "at least one real cover found")
        print(("      (private: %d of %d books have a cover in the file)"):format(found, #books))
    end)
end

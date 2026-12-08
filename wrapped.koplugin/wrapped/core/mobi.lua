--[[--
Finds the cover image inside a MOBI / AZW / AZW3 file. Pure Lua (file I/O only).

Why: KOReader's cover cache often has no cover for MOBI files (on the owner's
Kindle most .mobi rows say cover_fetched=Y but has_cover=NULL), and when it has
one it is a 78x117 thumbnail. The book file itself carries the original image.

Format (PalmDB + MOBI header + EXTH metadata):
  PalmDB header: 78 bytes; type+creator "BOOKMOBI" at 60; record count (u16) at 76;
                 then 8 bytes per record, the first 4 being the record's file offset.
  Record 0:      PalmDOC header (16 bytes), then the MOBI header: "MOBI" at 16,
                 header length (u32) at 20, first image record index at 108,
                 EXTH flags at 128 (0x40 = an EXTH block follows the MOBI header).
  EXTH:          "EXTH", length, record count, then records {type u32, length u32, data};
                 type 201 = cover offset, 202 = thumbnail offset (relative to the first image record).
Only the headers and the one image record are read, never the whole book.
--]]

local floor = math.floor

local mobi = {}

local function u16(s, i) local a, b = s:byte(i, i + 1); return a * 256 + b end
local function u32(s, i) local a, b, c, d = s:byte(i, i + 3); return ((a * 256 + b) * 256 + c) * 256 + d end

--- Image kind from magic bytes: "jpeg", "png", "gif" or nil.
function mobi.image_kind(bytes)
    if not bytes or #bytes < 4 then return nil end
    if bytes:sub(1, 3) == "\255\216\255" then return "jpeg" end
    if bytes:sub(1, 8) == "\137PNG\r\n\26\n" then return "png" end
    if bytes:sub(1, 4) == "GIF8" then return "gif" end
    return nil
end

--- Pixel size of a JPEG / PNG / GIF held in a string: w, h (or nil).
function mobi.image_size(bytes)
    local kind = mobi.image_kind(bytes)
    if kind == "png" and #bytes >= 24 then
        return u32(bytes, 17), u32(bytes, 21)
    elseif kind == "gif" and #bytes >= 10 then
        local function le16(i) return bytes:byte(i) + bytes:byte(i + 1) * 256 end
        return le16(7), le16(9)
    elseif kind == "jpeg" then
        local i = 3
        while i + 9 <= #bytes do
            if bytes:byte(i) ~= 0xFF then return nil end
            local marker = bytes:byte(i + 1)
            if marker == 0xD8 or (marker >= 0xD0 and marker <= 0xD7) or marker == 0x01 then
                i = i + 2
            else
                local len = u16(bytes, i + 2)
                -- SOF0..SOF15 except DHT (C4), JPG (C8), DAC (CC) carry the frame size
                if marker >= 0xC0 and marker <= 0xCF and marker ~= 0xC4 and marker ~= 0xC8 and marker ~= 0xCC then
                    return u16(bytes, i + 7), u16(bytes, i + 5)
                end
                i = i + 2 + len
            end
        end
    end
    return nil
end

--- Reads the cover from an open file handle.
--- Returns bytes, kind, how ("exth_cover" | "exth_thumb" | "first_image"), or nil, reason.
function mobi.cover_from_handle(f)
    local size = f:seek("end")
    f:seek("set", 0)
    local hdr = f:read(78)
    if not hdr or #hdr < 78 then return nil, "too short" end
    if hdr:sub(61, 68) ~= "BOOKMOBI" then return nil, "not a MOBI file" end
    local n = u16(hdr, 77)
    local list = f:read(n * 8)
    if not list or #list < n * 8 then return nil, "truncated record list" end
    local offsets = {}
    for i = 1, n do offsets[i] = u32(list, (i - 1) * 8 + 1) end
    offsets[n + 1] = size

    f:seek("set", offsets[1])
    local r0 = f:read(math.min(offsets[2] - offsets[1], 65536))
    if not r0 or r0:sub(17, 20) ~= "MOBI" then return nil, "no MOBI header" end
    local header_len = u32(r0, 21)
    local first_image = u32(r0, 109)
    local exth_flags = u32(r0, 129)

    local cover_off, thumb_off
    if floor(exth_flags / 0x40) % 2 == 1 then
        local p = 16 + header_len + 1
        if r0:sub(p, p + 3) == "EXTH" then
            local count = u32(r0, p + 8)
            p = p + 12
            for _ = 1, count do
                if p + 8 > #r0 then break end
                local typ, len = u32(r0, p), u32(r0, p + 4)
                if typ == 201 and len >= 12 then cover_off = u32(r0, p + 8) end
                if typ == 202 and len >= 12 then thumb_off = u32(r0, p + 8) end
                if len < 8 then break end
                p = p + len
            end
        end
    end

    local function record(index)  -- 0-based record index -> bytes
        if index < 0 or index >= n then return nil end
        local from, to = offsets[index + 1], offsets[index + 2]
        if to <= from or to - from > 20 * 1024 * 1024 then return nil end
        f:seek("set", from)
        return f:read(to - from)
    end

    local tries = {}
    if cover_off and cover_off ~= 0xFFFFFFFF then tries[#tries + 1] = { first_image + cover_off, "exth_cover" } end
    if thumb_off and thumb_off ~= 0xFFFFFFFF then tries[#tries + 1] = { first_image + thumb_off, "exth_thumb" } end
    if first_image ~= 0xFFFFFFFF then tries[#tries + 1] = { first_image, "first_image" } end
    for _, t in ipairs(tries) do
        local bytes = record(t[1])
        local kind = mobi.image_kind(bytes)
        if kind then return bytes, kind, t[2] end
    end
    return nil, "no cover image"
end

--- Cover of the file at `path`: bytes, kind, how; or nil, reason.
function mobi.cover(path)
    local f = io.open(path, "rb")
    if not f then return nil, "cannot open" end
    local ok, bytes, kind, how = pcall(mobi.cover_from_handle, f)
    f:close()
    if not ok then return nil, tostring(bytes) end
    return bytes, kind, how
end

--- Extensions this parser understands.
mobi.EXTENSIONS = { mobi = true, azw = true, azw3 = true, prc = true, pdb = false }

return mobi

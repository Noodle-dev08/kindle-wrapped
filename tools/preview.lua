--[[--
Off-device preview: renders the nine e-ink screens to PNG files using KOReader's
own Blitbuffer and FreeType code, so layouts can be checked without a Kindle.

  luajit tools/preview.lua <koreader-source-dir> [out-dir] [real|demo|sparse|empty] [color]

Add "color" to draw them as a colour e-ink screen would (core/palette.lua).

Needs a KOReader source checkout (for base/ffi/blitbuffer.lua, freetype.lua and
frontend/ui/rendertext.lua) and libfreetype + libz (WSL Ubuntu has both). Device
modules are stubbed; covers use the typographic fallback, unless the private
KOReader cover cache is present (then its real 78x117 covers are used, upscaled).
This is a developer tool: the Kindle draws the screens with this same code.
--]]

local ffi = require("ffi")

local KO = assert(arg[1], "usage: luajit tools/preview.lua <koreader-source-dir> [out-dir] [mode]")
local OUT = arg[2] or "tmp/preview"
local MODE = arg[3] or "demo"
local COLOR = arg[4] == "color"
local ROOT = (arg[0]:match("^(.*)/tools/preview%.lua$")) or "."
local W, H = 1072, 1448

package.path = table.concat({
    ROOT .. "/wrapped.koplugin/?.lua", ROOT .. "/tests/?.lua",
    KO .. "/base/?.lua", KO .. "/frontend/?.lua", package.path,
}, ";")

-- Native libraries the way KOReader names them.
ffi.loadlib = function(name, version)
    if name == "blitbuffer" then error("no C blitbuffer here: use the Lua one") end
    return ffi.load("lib" .. name .. ".so" .. (version and ("." .. version) or ""))
end

-- Stubs for the KOReader modules our drawing code touches ------------------------
local function stub(name, value) package.preload[name] = function() return value end end
stub("ffi/util", { idiv = function(a, b) return math.floor(a / b) end, template = function(s) return s end })
stub("logger", { info = function() end, warn = function(...) print("WARN", ...) end, err = print, dbg = function() end })
stub("cache", { new = function() local t = {}
    return { check = function(_, k) return t[k] end, insert = function(_, k, v) t[k] = v end } end })
stub("ui/font", { fallbacks = {}, getFace = function() return nil end })
stub("device", { screen = { getWidth = function() return W end, getHeight = function() return H end,
    scaleBySize = function(_, x) return x end, getDPI = function() return 300 end },
    model = "Kindle PaperWhite4", hasKeys = function() return false end, isKindle = function() return false end })
stub("util", { splitToChars = function(text)
    local t = {}
    for ch in (text or ""):gmatch("[%z\1-\127\194-\244][\128-\191]*") do t[#t + 1] = ch end
    return t
end })

local Blitbuffer = require("ffi/blitbuffer")
local fonts = require("wrapped/ui/fonts")
fonts.init(ROOT .. "/wrapped.koplugin")
local draw = require("wrapped/ui/draw")

-- PNG writer (8-bit gray, or 8-bit RGB in colour) on zlib -------------------------
ffi.cdef[[
unsigned long compressBound(unsigned long sourceLen);
int compress2(uint8_t *dest, unsigned long *destLen, const uint8_t *source, unsigned long sourceLen, int level);
unsigned long crc32(unsigned long crc, const uint8_t *buf, unsigned int len);
]]
local zlib = ffi.load("libz.so.1")
local function be32(v) return string.char(bit.band(bit.rshift(v, 24), 255), bit.band(bit.rshift(v, 16), 255),
    bit.band(bit.rshift(v, 8), 255), bit.band(v, 255)) end
local function chunk(kind, data)
    local crc = zlib.crc32(0, ffi.cast("const uint8_t *", kind .. data), #kind + #data)
    return be32(#data) .. kind .. data .. be32(tonumber(crc))
end
local function write_png(bb, path, rgb)
    local w, h = bb:getWidth(), bb:getHeight()
    local n = rgb and 3 or 1
    local row = w * n + 1
    local raw = ffi.new("uint8_t[?]", row * h)
    for y = 0, h - 1 do
        raw[y * row] = 0
        for x = 0, w - 1 do
            local i = y * row + 1 + x * n
            if rgb then
                local c = bb:getPixel(x, y):getColorRGB24()
                raw[i], raw[i + 1], raw[i + 2] = c.r, c.g, c.b
            else
                raw[i] = bb:getPixel(x, y):getColor8().a
            end
        end
    end
    local cap = ffi.new("unsigned long[1]", zlib.compressBound(row * h))
    local out = ffi.new("uint8_t[?]", cap[0])
    assert(zlib.compress2(out, cap, raw, row * h, 6) == 0)
    local f = assert(io.open(path, "wb"))
    f:write("\137PNG\r\n\26\n", chunk("IHDR", be32(w) .. be32(h) .. (rgb and "\8\2\0\0\0" or "\8\0\0\0\0")),
        chunk("IDAT", ffi.string(out, cap[0])), chunk("IEND", ""))
    f:close()
end

-- Data -----------------------------------------------------------------------------
local stats = require("wrapped/core/stats")
local db = require("wrapped/core/db")
local synthetic = require("wrapped/core/synthetic")
local sqlite = require("helpers/sqlite")
local branding = dofile(ROOT .. "/wrapped.koplugin/branding.lua")

local function from_db(conn, year, statuses, now)
    local raw = db.collect(conn:query_fn(), year)
    return stats.build(raw, { statuses = statuses, branding = branding, now = now })
end

local data
local year = 2026
if MODE == "real" then
    -- The owner's private statistics (never in git); statuses from the sidecars pulled earlier.
    local conn = sqlite.open(ROOT .. "/fixtures/private/statistics.sqlite3")
    local statuses = {}
    local ok, side = pcall(dofile, ROOT .. "/tmp/statuses.lua")
    if ok then statuses = side end
    data = from_db(conn, year, statuses)
else
    local conn = sqlite.open(":memory:")
    local gen = synthetic.generate(year, { seed = 2026, until_ts = os.time({ year = year, month = 12, day = 31, hour = 23 }) })
    synthetic.load(conn:query_fn(), gen)
    data = from_db(conn, year, gen.statuses, os.time({ year = year, month = 12, day = 31, hour = 23 }))
    data.demo = true
    if MODE == "sparse" then
        -- A new reader: a few short days, one book, nothing finished.
        data.top_books = { data.top_books[1] }
        data.top_authors = { data.top_authors[1] }
        data.library = {}
    elseif MODE == "empty" then
        local c2 = sqlite.open(":memory:")
        synthetic.load(c2:query_fn(), { books = {}, views = {}, statuses = {} })
        data = from_db(c2, year, {})
    end
end

-- Covers: real ones from the private KOReader cache when present (78x117 thumbnails).
local covers = { get = function() return nil end }
do
    local path = ROOT .. "/fixtures/private/koreader/settings/bookinfo_cache.sqlite3"
    local f = io.open(path, "rb")
    local ok_z, zstd = pcall(ffi.load, "libzstd.so.1")
    if f and ok_z and MODE == "real" then
        f:close()
        pcall(ffi.cdef, [[unsigned long long ZSTD_getFrameContentSize(const void *src, size_t srcSize);
            size_t ZSTD_decompress(void *dst, size_t dstCapacity, const void *src, size_t compressedSize);]])
        local conn = sqlite.open(path)
        local by_title = {}
        for _, r in ipairs(conn:query("SELECT title, cover_w, cover_h, cover_bb_stride, cover_bb_data FROM bookinfo WHERE has_cover='Y'")) do
            if r[1] then by_title[r[1]] = r end
        end
        local layout = require("wrapped/core/layout")
        local titles = {}
        for _, b in ipairs(data.top_books) do titles[b.cover_key] = b.title end
        for _, b in ipairs(data.library) do titles[b.cover_key] = b.title end
        covers.get = function(_, key, w, h)
            local r = by_title[titles[key] or ""]
            if not r then return nil end
            local size = tonumber(zstd.ZSTD_getFrameContentSize(r[5], #r[5]))
            local buf = ffi.new("uint8_t[?]", size)
            zstd.ZSTD_decompress(buf, size, r[5], #r[5])
            local src = Blitbuffer.new(r[2], r[3], Blitbuffer.TYPE_BB8, buf, r[4])
            local fit = layout.cover_fit(r[2], r[3], w, h)
            local scaled = src:scale(fit.w, fit.h)
            local out = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
            out:blitFrom(scaled, 0, 0, fit.x, fit.y, w, h)
            return out
        end
    end
end

-- Render ---------------------------------------------------------------------------
local SCREENS = { "intro", "hours", "top_book", "streak", "rhythm", "top5", "authors", "library", "share" }
os.execute('mkdir -p "' .. OUT .. '"')
local state = { share = { status = "on", url = "http://192.168.1.23:8080/?k=0123456789abcdef01234567" } }
-- QR: KOReader's ffi/qrencode needs libqrencode, absent here; draw a placeholder instead.
package.preload["ffi/qrencode"] = function()
    return { qrcode = function()
        local grid = {}
        for x = 1, 29 do
            grid[x] = {}
            for y = 1, 29 do grid[x][y] = ((x * 7 + y * 13 + x * y) % 5 < 2) and 1 or -1 end
        end
        return true, grid
    end }
end
for i, name in ipairs(SCREENS) do
    local screen = require("wrapped/ui/screens/" .. name)
    local bb = Blitbuffer.new(W, H, COLOR and Blitbuffer.TYPE_BBRGB32 or Blitbuffer.TYPE_BB8)
    draw.set_color_mode(draw.can_color(bb, COLOR))
    bb:fill(draw.PAPER)
    local ctx = {
        bb = bb, W = W, H = H, u = W / 536, pad = math.floor(40 * W / 536),
        data = data, branding = branding, covers = covers, index = i, total = #SCREENS,
        device_label = "Paperwhite", state = state, plugin_path = ROOT .. "/wrapped.koplugin",
    }
    local t0 = os.clock()
    local ok, err = pcall(screen.paint, ctx)
    if not ok then print("FAIL", name, err) end
    local path = string.format("%s/%02d-%s.png", OUT, i, name)
    write_png(bb, path, COLOR)
    print(string.format("%-9s %s  (%.2f s)", name, ok and "ok" or "ERROR", os.clock() - t0), path)
end

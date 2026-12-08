--[[--
Draws one book cover: the REAL cover from ui/covers.lua when there is one, else
the typographic fallback (SCREENS.md "Covers: real covers only"). UNTESTED ON DEVICE.

Fallbacks, by size:
  large (>= 70 mockup px wide): black block, paper inner border, title in caps,
         dithered circle, author in caps (the screen-3 design)
  small: one of the mockup's eight pattern tiles, picked from the title so the
         same book always gets the same tile
--]]

local bit = require("bit")

local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")

local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt

local cover = {}

local PAPER, INK = draw.PAPER, draw.INK

--- Stable hash of a string (FNV-1a, 32 bit) for picking a pattern: well mixed,
--- so titles ending in the same letter don't all get the same tile.
local function hash(s)
    local h = 2166136261
    for i = 1, #(s or "") do
        h = bit.bxor(h, s:byte(i))
        h = bit.tobit(bit.lshift(h, 24) + h * 403)   -- h * 16777619 mod 2^32, exactly
    end
    return bit.band(bit.rshift(h, 3), 0xFFFF)
end

--- Dithered disc: the dither tile clipped to a circle, row by row.
local function dither_disc(bb, cx, cy, r)
    for dy = -r, r do
        local half = floor(sqrt(r * r - dy * dy))
        if half > 0 then draw.dither(bb, cx - half, cy + dy, 2 * half, 1) end
    end
end

--- Frame variant: fill + a paper line inset by b (the mockup's inset box-shadow pair).
local function framed(bb, x, y, w, h, fill, u)
    draw.rect(bb, x, y, w, h, fill)
    local b = max(floor(2 * u), floor(w * 0.07))
    draw.outline(bb, x + b, y + b, w - 2 * b, h - 2 * b, max(1, floor(2 * u)), PAPER)
end

local VARIANTS = {
    function(bb, x, y, w, h, u) framed(bb, x, y, w, h, INK, u) end,
    function(bb, x, y, w, h, u)
        draw.dither(bb, x, y, w, h)
        draw.outline(bb, x, y, w, h, max(1, floor(2 * u)))
    end,
    function(bb, x, y, w, h, u) framed(bb, x, y, w, h, draw.gray(0x88), u) end,
    function(bb, x, y, w, h, u) draw.outline(bb, x, y, w, h, max(1, floor(2 * u))) end,
    function(bb, x, y, w, h, u)
        local stripe, pitch = max(1, floor(3 * u)), max(2, floor(7 * u))
        for sx = x, x + w - 1, pitch do draw.rect(bb, sx, y, min(stripe, x + w - sx), h) end
        draw.outline(bb, x, y, w, h, max(1, floor(2 * u)))
    end,
    function(bb, x, y, w, h, u)
        framed(bb, x, y, w, h, INK, u)
        draw.circle(bb, x + floor(w / 2), y + floor(h * 0.38), floor(w * 0.2), PAPER)
    end,
    function(bb, x, y, w, h, u)
        framed(bb, x, y, w, h, INK, u)
        draw.rect(bb, x, y + floor(h * 0.58), w, max(1, floor(h * 0.06)), PAPER)
    end,
    function(bb, x, y, w, h, u) framed(bb, x, y, w, h, draw.gray(0x44), u) end,
}

--- The screen-3 typographic cover, scaled to w x h (designed at 210 x 300).
local function typographic(ctx, book, x, y, w, h)
    local bb, u = ctx.bb, ctx.u
    local k = w / 210                      -- design scale relative to the hero size
    draw.rect(bb, x, y, w, h, INK)
    local inset = floor(12 * w / 210)      -- 12 mockup px at hero size
    local line = max(1, floor(2 * u * min(1, k * 1.5)))
    local ix, iy, iw, ih = x + inset, y + inset, w - 2 * inset, h - 2 * inset
    draw.outline(bb, ix, iy, iw, ih, line, PAPER)

    local pad_x, pad_y = floor(10 * w / 210), floor(18 * w / 210)
    local text_w = iw - 2 * pad_x - 2 * line

    -- Title: caps, up to 3 lines, shrinking if a word is too long.
    local title = (book.title or ""):upper()
    local size = 25 * w / 210
    local face, lines
    for _ = 1, 4 do
        face = fonts.face("serif_bold", size)
        lines = draw.wrap(face, title, text_w, 3)
        local widest = 0
        for _, l in ipairs(lines) do widest = max(widest, draw.width(face, l)) end
        if widest <= text_w then break end
        size = size * 0.85
    end
    local lh = floor(size * 1.15)
    draw.paragraph(bb, face, lines, ix + line + pad_x, iy + line + pad_y, lh, PAPER, "center", text_w)

    -- Dithered circle with a paper ring, centered.
    local r = floor(42 * w / 210)
    local cx, cy = x + floor(w / 2), y + floor(h / 2) + floor(6 * w / 210)
    dither_disc(bb, cx, cy, r)
    draw.circle(bb, cx, cy, r, PAPER, max(1, floor(2 * u * min(1, k * 1.5))))

    -- Author: small caps line at the bottom.
    local author = (book.author or ""):upper()
    if author ~= "" then
        local afont = fonts.face("sans_bold", max(6, 11 * w / 210))
        local tracking = floor(0.2 * 11 * w / 210)
        local alines = draw.wrap(afont, author, text_w, 1)
        local aw = draw.width(afont, alines[1] or "", tracking)
        local alh = floor(11 * 1.3 * w / 210)
        draw.text(bb, afont, alines[1] or "", ix + floor((iw - aw) / 2),
            draw.baseline(afont, iy + ih - line - pad_y - alh, alh), PAPER, tracking)
    end
end

--- Draws `book` (needs cover_key, title, author) at x, y in a w x h box.
--- opts.shadow: offset in device px for a #888 hard shadow (screen 3).
--- Returns true when the real cover was drawn.
function cover.draw(ctx, book, x, y, w, h, opts)
    opts = opts or {}
    local bb, u = ctx.bb, ctx.u
    x, y, w, h = floor(x), floor(y), floor(w), floor(h)
    if opts.shadow then draw.rect(bb, x + opts.shadow, y + opts.shadow, w, h, draw.gray(0x88)) end

    local img = ctx.covers and book and ctx.covers:get(book.cover_key, w, h)
    if img then
        bb:blitFrom(img, x, y, 0, 0, w, h)
        -- A hairline keeps pale covers from melting into the paper.
        draw.outline(bb, x, y, w, h, max(1, floor(u / 2)))
        return true
    end

    if w >= 70 * u then
        typographic(ctx, book or {}, x, y, w, h)
    else
        local v = VARIANTS[hash(book and book.title) % #VARIANTS + 1]
        draw.rect(bb, x, y, w, h, PAPER)
        v(bb, x, y, w, h, u)
    end
    return false
end

cover._hash = hash

return cover

--[[--
The two palettes of the e-ink screens, as 0xRRGGBB numbers: "gray" for
black-and-white Kindles (the original look) and "color" for colour e-ink
(Kaleido screens such as the Kindle Colorsoft or Kobo Libra Colour).

The colour palette is the story cards' brand palette (web/cards.js), so the
device and the phone tell the same story. Two rules keep it readable on colour
e-ink, whose colour layer is coarser and paler than its black layer:
  - Colour goes on fills and shapes (backgrounds, bars, shadows, rays, stars),
    never on small text: body and label text stays black, white or gray.
  - Ink and paper stay pure black and white: a tinted white would be dithered.

Pure module: no KOReader requires, so the colours are unit-tested
(contrast, and that the gray palette still matches the hand-tuned values).
--]]

local floor = math.floor

local palette = {}

palette.INK, palette.PAPER = 0x000000, 0xFFFFFF

-- The owner's brand palette (SCREENS.md, web/cards.js).
palette.BRAND = {
    charcoal = 0x1E1E1E, gray = 0xB4B4B4, pink = 0xFF5CAD, card = 0xFAC0DA, ink = 0x111111,
}

--- 0xVV gray level -> 0xVVVVVV.
function palette.gray(v) return v * 0x10101 end

function palette.rgb(c)
    return floor(c / 0x10000) % 0x100, floor(c / 0x100) % 0x100, c % 0x100
end

--- `a` laid over `b` at opacity t (the cards' rgba() over a background), rounded.
function palette.mix(a, b, t)
    local ar, ag, ab = palette.rgb(a)
    local br, bg, bb = palette.rgb(b)
    local function ch(x, y) return floor(x * t + y * (1 - t) + 0.5) end
    return ch(ar, br) * 0x10000 + ch(ag, bg) * 0x100 + ch(ab, bb)
end

--- Gray level 0..255 the way KOReader turns RGB into gray (Rec. 601 weights).
function palette.luma(c)
    local r, g, b = palette.rgb(c)
    return floor(0.299 * r + 0.587 * g + 0.114 * b + 0.5)
end

--- WCAG contrast ratio between two colours (1 .. 21).
function palette.contrast(a, b)
    local function lin(v)
        v = v / 255
        return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4
    end
    local function lum(c)
        local r, g, b = palette.rgb(c)
        return 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b)
    end
    local l1, l2 = lum(a), lum(b)
    if l1 < l2 then l1, l2 = l2, l1 end
    return (l1 + 0.05) / (l2 + 0.05)
end

local g, INK, PAPER = palette.gray, palette.INK, palette.PAPER
local B = palette.BRAND

-- Moods: bg, fg (text), accent, soft (secondary text), shadow, dots (halftone), rule.
-- Tones: the few per-screen colours that are not a mood colour.

-- Gray: Pink #FF5CAD has luminance 0x96 and Card Pink #FAC0DA 0xD5; both are lifted
-- a little so black text keeps strong contrast on the panel.
palette.GRAY = {
    moods = {
        hot   = { bg = g(0xB4), fg = INK,   accent = PAPER,   soft = g(0x2A), shadow = INK,     dots = g(0x96), rule = g(0x33) },
        night = { bg = g(0x1E), fg = PAPER, accent = g(0xA8), soft = g(0xB4), shadow = g(0x6E), dots = g(0x3A), rule = g(0x5A) },
        blush = { bg = g(0xDC), fg = INK,   accent = g(0x9A), soft = g(0x3A), shadow = INK,     dots = g(0xC4), rule = g(0x33) },
        paper = { bg = PAPER,   fg = INK,   accent = g(0x9A), soft = g(0x4A), shadow = g(0xA0), dots = g(0xDD), rule = g(0x33) },
    },
    tones = {
        streak = INK,                              -- the streak days in the calendars
        spines = { g(0xD8), g(0xA8), g(0x80) },    -- hours shelf, ordinary months
        spine_top = PAPER,                         -- hours shelf, the biggest month
        intro_spine = g(0x70),                     -- intro shelf, the third spine tone
        top_rays = g(0xC4), top_ring = g(0xAA),    -- top book spotlight
        top5_rule = g(0x80),                       -- top 5 row dividers
        clock_bar = g(0xA8), clock_peak = PAPER,   -- rhythm clock
        cover_sheet = g(0xEE),                     -- typographic fallback cover
    },
}

-- Colour: the cards' moods. Small text stays neutral (soft = the gray palette's).
palette.COLOR = {
    moods = {
        hot   = { bg = B.pink, fg = INK, accent = PAPER, soft = g(0x2A), shadow = INK,
                  dots = palette.mix(B.ink, B.pink, 0.16), rule = g(0x33) },
        night = { bg = B.charcoal, fg = PAPER, accent = B.pink, soft = g(0xB4), shadow = B.pink,
                  dots = palette.mix(B.pink, B.charcoal, 0.35), rule = g(0x5A) },
        blush = { bg = B.card, fg = INK, accent = B.pink, soft = g(0x3A), shadow = INK,
                  dots = palette.mix(B.pink, B.card, 0.3), rule = g(0x33) },
        paper = { bg = PAPER, fg = INK, accent = B.pink, soft = g(0x4A), shadow = B.pink,
                  dots = palette.mix(B.pink, PAPER, 0.2), rule = g(0x33) },
    },
    tones = {
        streak = B.pink,
        spines = { PAPER, B.card, B.gray },
        spine_top = B.pink,
        intro_spine = B.card,
        top_rays = palette.mix(B.pink, B.card, 0.42), top_ring = palette.mix(B.ink, B.card, 0.25),
        top5_rule = palette.mix(B.ink, B.pink, 0.35),
        clock_bar = PAPER, clock_peak = B.pink,
        cover_sheet = B.card,
    },
}

--- The palette for a mode: "color" or anything else for gray.
function palette.get(mode)
    return mode == "color" and palette.COLOR or palette.GRAY
end

return palette

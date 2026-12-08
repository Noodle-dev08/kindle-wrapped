--[[--
Screen 1, Intro (SCREENS.md "1 Intro", design/frames/01-intro.png):
the year, "Wrapped", one line of copy, and a shelf of 13 book spines.
--]]

local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")

local floor = math.floor

local intro = { hint = "Tap to begin →" }

-- Spines from the mockup: width, height (mockup px) and fill.
local SPINES = {
    { 30, 96, "solid" }, { 24, 70, "dither" }, { 34, 118, "solid" }, { 26, 84, "outline" },
    { 22, 104, "dither" }, { 32, 76, "solid" }, { 28, 112, "dither" }, { 24, 90, "solid" },
    { 34, 66, "outline" }, { 26, 120, "dither" }, { 30, 82, "solid" }, { 22, 100, "dither" },
    { 28, 72, "solid" },
}

local BODY = "Every page you turned this year, counted on the device you read it on."

function intro.paint(ctx)
    local bb, u, pad = ctx.bb, ctx.u, ctx.pad
    chrome.header(ctx, "Your year in books", ctx.data.demo and "Sample data" or ctx.device_label)

    local year_face = fonts.face("display", 168 * u)
    local wrapped_face = fonts.face("display_italic", 84 * u)
    local body_face = fonts.face("serif", 19 * u)
    local year_h, wrapped_h = floor(168 * 0.9 * u), floor(84 * u)
    local body_lh = floor(19 * 1.4 * u)
    local body_lines = draw.wrap(body_face, BODY, floor(360 * u))
    local title_h = year_h + floor(6 * u) + wrapped_h + floor((6 + 18) * u) + #body_lines * body_lh
    local shelf_h = floor(123 * u)

    local tops = chrome.stack(ctx, { title_h, shelf_h })

    -- Title block
    local y = tops[1]
    draw.text(bb, year_face, tostring(ctx.data.year), pad,
        draw.baseline(year_face, y, year_h), draw.INK, -floor(0.04 * 168 * u))
    y = y + year_h + floor(6 * u)
    draw.text(bb, wrapped_face, "Wrapped", pad,
        draw.baseline(wrapped_face, y, wrapped_h), draw.INK, -floor(0.02 * 84 * u))
    y = y + wrapped_h + floor((6 + 18) * u)
    draw.paragraph(bb, body_face, body_lines, pad, y, body_lh, draw.gray(0x33))

    -- Shelf: spines standing on a 3 px rule
    local rule_h = floor(3 * u)
    local base = tops[2] + shelf_h - rule_h
    local x, gap, line = pad, floor(6 * u), floor(2 * u)
    for _, s in ipairs(SPINES) do
        local w, h = floor(s[1] * u), floor(s[2] * u)
        if s[3] == "solid" then
            draw.rect(bb, x, base - h, w, h)
        elseif s[3] == "dither" then
            draw.dither(bb, x, base - h, w, h)
        else
            draw.outline(bb, x, base - h, w, h, line)
        end
        x = x + w + gap
    end
    draw.rect(bb, pad, base, ctx.W - 2 * pad, rule_h)

    chrome.footer(ctx, intro.hint)
end

return intro

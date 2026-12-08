--[[--
Screen 8, All covers (SCREENS.md "8 All covers", design/frames/08-*.png):
every finished book's cover on one screen; the grid adapts from 1 to 200+ books
(core/layout.lua cover_wall, unit-tested). UNTESTED ON DEVICE.
--]]

local blocks = require("wrapped/ui/widgets/blocks")
local chrome = require("wrapped/ui/widgets/chrome")
local cover = require("wrapped/ui/widgets/cover")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")
local layout = require("wrapped/core/layout")

local floor = math.floor

local screen = { hint = "Tap to continue →", uses_covers = true }

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local books = ctx.data.library or {}
    chrome.header(ctx, "07 · Library", ctx.index .. " / " .. ctx.total)

    local lead_face = fonts.face("serif", 24 * u)
    local lead_h = floor(24 * 1.3 * u)
    local count_face = fonts.face("display", 40 * u)
    local count_h = floor(40 * 1.1 * u)
    local heading_h = lead_h + count_h

    local gap = floor(20 * u)
    local avail = ctx.H - 2 * pad - chrome.header_height(ctx) - chrome.footer_height(ctx)
    local area_h = avail - heading_h - 3 * gap
    local tops = chrome.stack(ctx, { heading_h, area_h })

    draw.text(bb, lead_face, "Every book you finished", pad, draw.baseline(lead_face, tops[1], lead_h))
    draw.text(bb, count_face, format.plural(#books, "book"), pad,
        draw.baseline(count_face, tops[1] + lead_h, count_h), draw.INK, -floor(0.02 * 40 * u))

    if #books == 0 then
        blocks.empty(ctx, tops[2], area_h,
            "Mark a book as finished in KOReader and its cover joins this wall.")
    else
        local wall = layout.cover_wall(#books, { x = pad, y = tops[2], w = W - 2 * pad, h = area_h }, u)
        for i, cell in ipairs(wall.cells) do
            cover.draw(ctx, books[i], cell.x, cell.y, cell.w, cell.h)
        end
    end

    chrome.footer(ctx, screen.hint)
end

return screen

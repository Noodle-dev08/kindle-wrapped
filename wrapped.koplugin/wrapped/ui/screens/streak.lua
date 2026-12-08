--[[--
Screen 4, Streak (SCREENS.md "4 Streak", design/frames/04-streak.png):
longest run of reading days, a 53 x 7 year heatmap, days read and the biggest day.
UNTESTED ON DEVICE.
--]]

local blocks = require("wrapped/ui/widgets/blocks")
local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")
local layout = require("wrapped/core/layout")

local floor = math.floor

local screen = { hint = "Tap to continue →" }

-- Level 0 = no reading; 1..4 = quartile of reading time among days read.
local LEVELS = { [0] = 0xDA, 0xB5, 0x88, 0x44, 0x11 }

local function sentence(streak)
    if not streak or (streak.days or 0) == 0 then return "No reading days yet this year." end
    if streak.days == 1 then return "One day so far. Every streak starts with one night." end
    return format.date_long(streak.start) .. " to " .. format.date_long(streak["end"]) ..
        ", without missing a night."
end

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local data = ctx.data
    chrome.header(ctx, "03 · Consistency", ctx.index .. " / " .. ctx.total)

    -- Text block
    local lead_face = fonts.face("serif", 24 * u)
    local lead_h = floor(24 * 1.3 * u)
    local body_face = fonts.face("serif", 18 * u)
    local body_lh = floor(18 * 1.4 * u)
    local body = draw.wrap(body_face, sentence(data.streak), W - 2 * pad, 2)
    local num_h = blocks.big_number_height(ctx, 128)
    local text_h = lead_h + floor(4 * u) + num_h + floor(4 * u) + #body * body_lh

    -- Heatmap geometry: width-driven, the mockup's 7 px cell / 1.5 px gap
    local grid = layout.heatmap_grid(data.year)
    local cell, gap = layout.heatmap_cell(W - 2 * pad, grid.cols)
    local grid_h = 7 * cell + 6 * gap
    local months_h = floor(11 * 1.3 * u)
    local map_h = grid_h + floor(6 * u) + months_h

    local strip_h = blocks.strip_height(ctx, 34)
    local tops = chrome.stack(ctx, { text_h, map_h, strip_h })

    local y = tops[1]
    draw.text(bb, lead_face, "Your longest streak", pad, draw.baseline(lead_face, y, lead_h))
    y = y + lead_h + floor(4 * u)
    local days = data.streak and data.streak.days or 0
    blocks.big_number(ctx, pad, y, tostring(days), days == 1 and "day" or "days", 128, 44)
    y = y + num_h + floor(4 * u)
    draw.paragraph(bb, body_face, body, pad, y, body_lh, draw.gray(0x33))

    -- Heatmap: weeks are columns (Sunday on top), like the mockup.
    y = tops[2]
    local levels = layout.heat_levels(data.heatmap or {})
    local colors = {}
    for k, v in pairs(LEVELS) do colors[k] = draw.gray(v) end
    for date, pos in pairs(grid.cells) do
        local lvl = levels[date] or 0
        draw.rect(bb, pad + pos.col * (cell + gap), y + pos.row * (cell + gap), cell, cell, colors[lvl])
    end
    local mface = fonts.face("sans_bold", 11 * u)
    for m = 1, 11, 2 do
        local col = grid.month_cols[m] or 0
        draw.text(bb, mface, format.month_short(m), pad + col * (cell + gap),
            draw.baseline(mface, y + grid_h + floor(6 * u), months_h), draw.gray(0x33))
    end

    local biggest = data.biggest_day
    blocks.strip(ctx, tops[3], {
        { value = tostring(data.totals.days_read or 0), small = " of " .. (data.days_in_year or 365),
          label = "days you opened a book" },
        { value = biggest and format.hm(biggest.seconds) or "–", label = "your biggest single day" },
    }, 34, "left")

    chrome.footer(ctx, screen.hint)
end

return screen

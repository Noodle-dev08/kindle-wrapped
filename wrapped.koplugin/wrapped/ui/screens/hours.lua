--[[--
Screen 2, Hours (SCREENS.md "2 Hours", design/frames/02-hours.png):
total hours, the days-and-hours sentence, and 12 monthly bars.
--]]

local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")
local layout = require("wrapped/core/layout")

local floor = math.floor

local hours = { hint = "Tap to continue →" }

local function sentence(total_hours, seconds)
    if seconds <= 0 then return "Open a book and this number starts counting." end
    if total_hours == 0 then return "A first taste. Every reading year starts with a few pages." end
    local d, h = format.days_hours(total_hours)
    if d == 0 then
        return "That is " .. format.plural(h, "hour") .. " of reading without sleeping."
    end
    return "That is " .. format.plural(d, "day") .. " and " .. format.plural(h, "hour") ..
        " of reading without sleeping."
end

-- "October" (bold) + " was your biggest month, with 21 hours."
local function caption(monthly, top)
    if not top then return nil, "No reading recorded yet this year." end
    local secs = monthly[top]
    local amount = secs >= 3600 and format.plural(format.whole_hours(secs), "hour")
        or format.plural(math.floor(secs / 60), "minute")
    return format.month_name(top), " was your biggest month, with " .. amount .. "."
end

function hours.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local data = ctx.data
    chrome.header(ctx, "01 · Time", ctx.index .. " / " .. ctx.total)

    local seconds = data.totals.seconds or 0
    local total = format.whole_hours(seconds)
    -- Under an hour, the big number counts minutes instead of showing "0 hours".
    local big, unit = total, total == 1 and "hour" or "hours"
    if seconds > 0 and total == 0 then
        big = math.floor(seconds / 60)
        unit = big == 1 and "minute" or "minutes"
    end
    local lead_face = fonts.face("serif", 26 * u)
    local num_face = fonts.face("display", 186 * u)
    local unit_face = fonts.face("display_italic", 54 * u)
    local body_face = fonts.face("serif", 19 * u)
    local lead_h, num_h = floor(26 * 1.3 * u), floor(186 * 0.95 * u)
    local body_lh = floor(19 * 1.4 * u)
    local body_lines = draw.wrap(body_face, sentence(total, seconds), floor(380 * u))
    local text_h = lead_h + floor(2 * u) + num_h + floor(2 * u) + #body_lines * body_lh

    local bars_h, letters_h = floor(150 * u), floor(15 * u)
    local cap_face, cap_bold = fonts.face("serif", 17 * u), fonts.face("serif_bold", 17 * u)
    local cap_lh = floor(17 * 1.4 * u)
    local chart_h = bars_h + floor(8 * u) + letters_h + floor(14 * u) + cap_lh

    local tops = chrome.stack(ctx, { text_h, chart_h })

    -- Text block
    local y = tops[1]
    draw.text(bb, lead_face, "This year you read for", pad, draw.baseline(lead_face, y, lead_h))
    y = y + lead_h + floor(2 * u)
    local base = draw.baseline(num_face, y, num_h)
    local nw = draw.text(bb, num_face, tostring(big), pad, base, draw.INK, -floor(0.05 * 186 * u))
    draw.text(bb, unit_face, unit, pad + nw + floor(14 * u), base)
    y = y + num_h + floor(2 * u)
    draw.paragraph(bb, body_face, body_lines, pad, y, body_lh, draw.gray(0x33))

    -- Chart: 12 bars spread edge to edge on a 3 px rule
    y = tops[2]
    local rule_h, bw = floor(3 * u), floor(28 * u)
    local area_h = bars_h - rule_h
    local heights, top = layout.bar_heights(data.monthly_seconds, area_h, floor(3 * u))
    local step = (W - 2 * pad - bw) / 11
    local letter_face = fonts.face("sans_bold", 12 * u)
    for m = 1, 12 do
        local x = floor(pad + (m - 1) * step)
        local h = heights[m]
        local bar_top = y + area_h - h
        if m == top then
            draw.rect(bb, x, bar_top, bw, h)
        elseif h > 0 then
            draw.dither(bb, x, bar_top, bw, h)
            draw.rect(bb, x, bar_top, bw, math.min(h, floor(2 * u)))   -- crisp top edge
        end
        local letter = format.month_letter(m)
        local lw = draw.width(letter_face, letter)
        draw.text(bb, letter_face, letter, x + floor((bw - lw) / 2),
            draw.baseline(letter_face, y + bars_h + floor(8 * u), letters_h), draw.gray(0x33))
    end
    draw.rect(bb, pad, y + area_h, W - 2 * pad, rule_h)

    local bold, rest = caption(data.monthly_seconds, top)
    local cy = y + bars_h + floor(8 * u) + letters_h + floor(14 * u)
    local x = pad
    if bold then
        x = x + draw.text(bb, cap_bold, bold, x, draw.baseline(cap_bold, cy, cap_lh))
    end
    draw.text(bb, cap_face, rest, x, draw.baseline(cap_face, cy, cap_lh))

    chrome.footer(ctx, hours.hint)
end

return hours

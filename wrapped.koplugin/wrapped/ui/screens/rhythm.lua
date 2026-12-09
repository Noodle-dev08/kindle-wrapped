--[[--
Screen 5, Rhythm (SCREENS.md "5 Rhythm", design/frames/05-rhythm.png):
the reading archetype, its sentence, and 24 hourly bars. UNTESTED ON DEVICE.
--]]

local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")
local layout = require("wrapped/core/layout")

local floor, max = math.floor, math.max

local screen = { hint = "Tap to continue →" }

--- The archetype name at the largest size (92 mockup px down to 56) that fits; else 2 lines.
local function name_layout(name, avail, u)
    local size = 92
    local face = fonts.face("display_black_italic", size * u)
    local track = function(s) return -floor(0.03 * s * u) end
    while draw.width(face, name, track(size)) > avail and size > 56 do
        size = size * 0.92
        face = fonts.face("display_black_italic", size * u)
    end
    local lines = { name }
    if draw.width(face, name, track(size)) > avail then lines = draw.wrap(face, name, avail, 2) end
    return face, lines, floor(size * 1.0 * u), track(size)
end

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local data = ctx.data
    local arch = data.archetype or {}
    chrome.header(ctx, "04 · Rhythm", ctx.index .. " / " .. ctx.total)

    local avail = W - 2 * pad
    local lead_face = fonts.face("serif", 24 * u)
    local lead_h = floor(24 * 1.3 * u)
    local name_face, name_lines, name_lh, name_track = name_layout(arch.name or "Reader", avail, u)
    local body_face = fonts.face("serif", 19 * u)
    local body_lh = floor(19 * 1.4 * u)
    -- Keep "10 PM" together on one line (no-break space).
    local detail = (arch.detail or ""):gsub("(%d) ([AP]M)", "%1\194\160%2")
    local body = draw.wrap(body_face, detail, floor(400 * u), 4)
    local also_face = fonts.face("serif_italic", 16 * u)
    local also_h = arch.runner_up and floor(16 * 1.4 * u) + floor(6 * u) or 0
    local text_h = lead_h + floor(4 * u) + #name_lines * name_lh + floor(14 * u) + #body * body_lh + also_h

    local bars_h, labels_h = floor(140 * u), floor(12 * 1.3 * u)
    local chart_h = bars_h + floor(8 * u) + labels_h
    local tops = chrome.stack(ctx, { text_h, chart_h })

    local y = tops[1]
    local lead = arch.key == "getting_started" and "So far, you are" or "That makes you a"
    draw.text(bb, lead_face, lead, pad, draw.baseline(lead_face, y, lead_h))
    y = y + lead_h + floor(4 * u)
    for i, line in ipairs(name_lines) do
        draw.text(bb, name_face, line, pad, draw.baseline(name_face, y + (i - 1) * name_lh, name_lh),
            draw.INK, name_track)
    end
    y = y + #name_lines * name_lh + floor(14 * u)
    draw.paragraph(bb, body_face, body, pad, y, body_lh, draw.gray(0x33))
    y = y + #body * body_lh
    if arch.runner_up then
        draw.text(bb, also_face, "Also a bit of a " .. arch.runner_up .. ".", pad,
            draw.baseline(also_face, y + floor(6 * u), floor(16 * 1.4 * u)), draw.gray(0x33))
    end

    -- 24 bars on a 3 px rule; the peak hour solid, the others dithered with a crisp top.
    y = tops[2]
    local rule = floor(3 * u)
    local area = bars_h - rule
    local hourly = data.hourly_seconds or {}
    local values = {}
    for h = 1, 24 do values[h] = hourly[h] or 0 end
    local heights, top = layout.bar_heights(values, area - floor(4 * u), floor(2 * u))
    local bw = floor(15 * u)
    local step = (avail - bw) / 23
    for h = 1, 24 do
        local x = floor(pad + (h - 1) * step)
        local bh = heights[h]
        if bh > 0 then
            if h == top then
                draw.rect(bb, x, y + area - bh, bw, bh)
            else
                draw.dither(bb, x, y + area - bh, bw, bh)
                draw.rect(bb, x, y + area - bh, bw, math.min(bh, floor(2 * u)))
            end
        end
    end
    draw.rect(bb, pad, y + area, avail, rule)

    local lface = fonts.face("sans_bold", 12 * u)
    for _, hour in ipairs({ 0, 6, 12, 18, 23 }) do
        local label = format.hour_label(hour)
        local lw = draw.width(lface, label)
        local cx = floor(pad + hour * step + bw / 2)
        local x = math.min(W - pad - lw, max(pad, cx - floor(lw / 2)))
        draw.text(bb, lface, label, x, draw.baseline(lface, y + bars_h + floor(8 * u), labels_h), draw.gray(0x33))
    end

    chrome.footer(ctx, screen.hint)
end

return screen

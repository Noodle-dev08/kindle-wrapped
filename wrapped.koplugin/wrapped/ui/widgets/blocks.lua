--[[--
Building blocks shared by several screens. All sizes are mockup px times ctx.u.
UNTESTED ON DEVICE.
--]]

local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")

local floor = math.floor

local blocks = {}

--- Height of a stat strip with values of `value_px` (3 px rule, 14 px gap, value, label).
function blocks.strip_height(ctx, value_px)
    local u = ctx.u
    return floor(3 * u) + floor(14 * u) + floor(value_px * 1.2 * u) + floor(13 * 1.4 * u)
end

--- A row of stat cells under a 3 px rule, separated by 2 px vertical lines.
--- cells: { { value = "18h 24m", small = " of 365" (optional), label = "time spent" }, ... }
--- align: "center" (screen 3) or "left" (screen 4, 18 px padding after a divider).
function blocks.strip(ctx, top, cells, value_px, align)
    local bb, u, pad = ctx.bb, ctx.u, ctx.pad
    local width = ctx.W - 2 * pad
    local rule = floor(3 * u)
    draw.rect(bb, pad, top, width, rule)
    local y = top + rule + floor(14 * u)
    local value_h, label_h = floor(value_px * 1.2 * u), floor(13 * 1.4 * u)
    local vface = fonts.face("display", value_px * u)
    local sface = fonts.face("serif", 18 * u)
    local lface = fonts.face("sans", 13 * u)
    local col_w = width / #cells
    local divider = floor(2 * u)
    for i, c in ipairs(cells) do
        local cx = floor(pad + (i - 1) * col_w)
        if i > 1 then draw.rect(bb, cx, y - floor(2 * u), divider, value_h + label_h + floor(2 * u)) end
        local vw = draw.width(vface, c.value)
        local sw = c.small and draw.width(sface, c.small) or 0
        local lw = draw.width(lface, c.label)
        local x_value, x_label
        if align == "left" then
            local inner = cx + (i > 1 and floor(18 * u) + divider or 0)
            x_value, x_label = inner, inner
        else
            x_value = cx + floor((col_w - vw - sw) / 2)
            x_label = cx + floor((col_w - lw) / 2)
        end
        local base = draw.baseline(vface, y, value_h)
        draw.text(bb, vface, c.value, x_value, base)
        if c.small then draw.text(bb, sface, c.small, x_value + vw, base) end
        draw.text(bb, lface, c.label, x_label, draw.baseline(lface, y + value_h, label_h), draw.gray(0x33))
    end
end

--- "23" (display) + "days" (italic) on one baseline. Returns the block height.
function blocks.big_number(ctx, x, top, number, unit, num_px, unit_px)
    local bb, u = ctx.bb, ctx.u
    local nface = fonts.face("display", num_px * u)
    local uface = fonts.face("display_italic", unit_px * u)
    local h = floor(num_px * 0.95 * u)
    local base = draw.baseline(nface, top, h)
    local nw = draw.text(bb, nface, number, x, base, draw.INK, -floor(0.04 * num_px * u))
    if unit then draw.text(bb, uface, unit, x + nw + floor(12 * u), base) end
    return h
end

function blocks.big_number_height(ctx, num_px) return floor(num_px * 0.95 * ctx.u) end

--- A centered message for screens with nothing to show yet.
function blocks.empty(ctx, top, height, text)
    local face = fonts.face("serif_italic", 22 * ctx.u)
    local lh = floor(22 * 1.4 * ctx.u)
    local lines = draw.wrap(face, text, floor(380 * ctx.u))
    local y = top + floor((height - #lines * lh) / 2)
    draw.paragraph(ctx.bb, face, lines, ctx.pad, y, lh, draw.gray(0x33), "center", ctx.W - 2 * ctx.pad)
end

return blocks

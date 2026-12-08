--[[--
Screen 6, Top 5 books (SCREENS.md "6 Top 5 books", design/frames/06-top-5.png):
rank, mini cover, title, author, a bar proportional to time, and the time.
Fewer than five books: "Your top 3" etc. UNTESTED ON DEVICE.
--]]

local blocks = require("wrapped/ui/widgets/blocks")
local chrome = require("wrapped/ui/widgets/chrome")
local cover = require("wrapped/ui/widgets/cover")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")

local floor, max = math.floor, math.max

local screen = { hint = "Tap to continue →", uses_covers = true }

local function heading(n)
    if n == 1 then return "Your top book" end
    return "Your top " .. n
end

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local books = ctx.data.top_books or {}
    chrome.header(ctx, "05 · Top 5", ctx.index .. " / " .. ctx.total)

    local head_face = fonts.face("display", 40 * u)
    local head_h = floor(40 * 1.15 * u)
    local row_pad, cover_w, cover_h = floor(10 * u), floor(42 * u), floor(60 * u)
    local title_face = fonts.face("serif_bold", 20 * u)
    local title_h = floor(20 * 1.15 * u)
    local author_face = fonts.face("serif_italic", 14 * u)
    local author_h = floor(14 * 1.3 * u)
    local bar_h = floor(7 * u)
    local text_h = title_h + floor(3 * u) + author_h + floor(3 * u) + bar_h
    local row_h = 2 * row_pad + max(cover_h, text_h)
    local rule = floor(2 * u)
    local n = math.min(5, #books)

    if n == 0 then
        local tops = chrome.stack(ctx, { head_h, floor(300 * u) })
        draw.text(bb, head_face, "Your top 5", pad, draw.baseline(head_face, tops[1], head_h))
        blocks.empty(ctx, tops[2], floor(300 * u), "Your most-read books of the year will line up here.")
        chrome.footer(ctx, screen.hint)
        return
    end

    local list_h = n * row_h + (n - 1) * rule
    local tops = chrome.stack(ctx, { head_h, list_h })
    draw.text(bb, head_face, heading(n), pad, draw.baseline(head_face, tops[1], head_h),
        draw.INK, -floor(0.02 * 40 * u))

    local rank_face = fonts.face("display", 40 * u)
    local time_face = fonts.face("sans_bold", 15 * u)
    local time_lh = floor(15 * 1.3 * u)
    local rank_w, gap, time_w = floor(34 * u), floor(12 * u), floor(58 * u)
    local top_seconds = max(1, books[1].seconds or 1)
    local text_x = pad + rank_w + gap + cover_w + gap
    local text_w = W - pad - time_w - gap - text_x

    local y = tops[2]
    for i = 1, n do
        local b = books[i]
        local cy = y + floor((row_h - cover_h) / 2)
        draw.text(bb, rank_face, tostring(i), pad, draw.baseline(rank_face, y + floor((row_h - head_h) / 2), head_h))
        cover.draw(ctx, b, pad + rank_w + gap, cy, cover_w, cover_h)

        local ty = y + floor((row_h - text_h) / 2)
        local title = draw.wrap(title_face, b.title or "", text_w, 1)[1] or ""
        draw.text(bb, title_face, title, text_x, draw.baseline(title_face, ty, title_h))
        ty = ty + title_h + floor(3 * u)
        local author = draw.wrap(author_face, b.author or "", text_w, 1)[1] or ""
        draw.text(bb, author_face, author, text_x, draw.baseline(author_face, ty, author_h), draw.gray(0x33))
        ty = ty + author_h + floor(3 * u)
        local bar_w = max(floor(4 * u), floor((b.seconds or 0) / top_seconds * math.min(190 * u, text_w)))
        draw.rect(bb, text_x, ty, bar_w, bar_h)

        -- Time at the right; "18h 24m" wraps after the hours if it does not fit.
        local t = format.hm(b.seconds or 0)
        local lines = { t }
        if draw.width(time_face, t) > time_w then lines = { t:match("^(%S+)"), t:match("%s(%S+)$") } end
        local block = #lines * time_lh
        for k, line in ipairs(lines) do
            local lw = draw.width(time_face, line)
            draw.text(bb, time_face, line, W - pad - lw,
                draw.baseline(time_face, y + floor((row_h - block) / 2) + (k - 1) * time_lh, time_lh))
        end

        y = y + row_h
        if i < n then
            draw.rect(bb, pad, y, W - 2 * pad, rule)
            y = y + rule
        end
    end

    chrome.footer(ctx, screen.hint)
end

return screen

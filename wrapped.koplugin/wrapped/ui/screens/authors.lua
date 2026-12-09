--[[--
Screen 7, Top authors (SCREENS.md "7 Top authors", design/frames/07-top-authors.png):
a monogram hero for the top author, then ranks 2 to 5 with bars. UNTESTED ON DEVICE.
--]]

local blocks = require("wrapped/ui/widgets/blocks")
local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")

local floor, max = math.floor, math.max

local screen = { hint = "Tap to continue →" }

local UTF8_CHAR = "[%z\1-\127\194-\244][\128-\191]*"

--- "Fyodor Dostoevsky" -> "FD"; "Homer" -> "H"; works for accented initials.
function screen.initials(name)
    local words = {}
    for w in (name or ""):gmatch("[^%s%.]+") do words[#words + 1] = w end
    if #words == 0 then return "?" end
    local first = words[1]:match(UTF8_CHAR) or ""
    local last = #words > 1 and (words[#words]:match(UTF8_CHAR) or "") or ""
    return (first .. last):upper()
end

local function books_label(n) return format.plural(n or 0, "book") end

-- Authors of books finished outside KOReader's statistics have no time (D22):
-- they show their book count instead of "0m".
local function timed(a) return (a.seconds or 0) >= 60 end
function screen.hero_line(a)
    if not timed(a) then return books_label(a.books) .. " finished" end
    return format.hm(a.seconds) .. " across " .. books_label(a.books)
end

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local authors = ctx.data.top_authors or {}
    chrome.header(ctx, "06 · Authors", ctx.index .. " / " .. ctx.total)

    local lead_face = fonts.face("serif", 24 * u)
    local lead_h = floor(24 * 1.3 * u)
    if #authors == 0 then
        local tops = chrome.stack(ctx, { lead_h, floor(300 * u) })
        draw.text(bb, lead_face, "Your top author", pad, draw.baseline(lead_face, tops[1], lead_h))
        blocks.empty(ctx, tops[2], floor(300 * u), "The writers you spent the most time with will appear here.")
        chrome.footer(ctx, screen.hint)
        return
    end

    -- Hero geometry
    local d = floor(84 * u)
    local name_face = fonts.face("display", 40 * u)
    local name_lh = floor(40 * 1.05 * u)
    local text_x = pad + d + floor(20 * u)
    local name_w = W - pad - text_x
    local hero = authors[1]
    local name_lines = draw.wrap(name_face, hero.name or "", name_w, 2, -floor(0.02 * 40 * u))
    local sub_face = fonts.face("serif", 18 * u)
    local sub_h = floor(18 * 1.4 * u)
    local hero_text_h = #name_lines * name_lh + floor(6 * u) + sub_h
    local hero_h = lead_h + floor(14 * u) + max(d, hero_text_h)

    -- Rows 2..5
    local rows = math.min(4, #authors - 1)
    local row_pad, rule = floor(12 * u), floor(2 * u)
    local rname_face = fonts.face("serif_bold", 21 * u)
    local rname_h = floor(21 * 1.1 * u)
    local bar_h = floor(7 * u)
    local time_face, books_face = fonts.face("sans_bold", 15 * u), fonts.face("sans", 13 * u)
    local time_h, books_h = floor(15 * 1.3 * u), floor(13 * 1.3 * u)
    local row_h = 2 * row_pad + max(rname_h + floor(6 * u) + bar_h, time_h + books_h)
    local list_h = rows * (rule + row_h)

    local tops = chrome.stack(ctx, rows > 0 and { hero_h, list_h } or { hero_h })
    local y = tops[1]
    draw.text(bb, lead_face, "Your top author", pad, draw.baseline(lead_face, y, lead_h))
    y = y + lead_h + floor(14 * u)

    -- Monogram: black disc, a paper ring 4-6 px inside, initials in paper.
    local r = floor(d / 2)
    local cx, cy = pad + r, y + floor(max(d, hero_text_h) / 2)
    draw.circle(bb, cx, cy, r, draw.INK)
    draw.circle(bb, cx, cy, r - floor(4 * u), draw.PAPER, floor(2 * u))
    local mono_face = fonts.face("display", 34 * u)
    local initials = screen.initials(hero.name)
    local iw = draw.width(mono_face, initials)
    local ih = floor(34 * 1.0 * u)
    draw.text(bb, mono_face, initials, cx - floor(iw / 2), draw.baseline(mono_face, cy - floor(ih / 2), ih), draw.PAPER)

    local ty = y + floor((max(d, hero_text_h) - hero_text_h) / 2)
    for i, line in ipairs(name_lines) do
        draw.text(bb, name_face, line, text_x, draw.baseline(name_face, ty + (i - 1) * name_lh, name_lh),
            draw.INK, -floor(0.02 * 40 * u))
    end
    ty = ty + #name_lines * name_lh + floor(6 * u)
    draw.text(bb, sub_face, screen.hero_line(hero),
        text_x, draw.baseline(sub_face, ty, sub_h), draw.gray(0x33))

    -- Ranks 2..5: bars relative to the top author, at most 230 mockup px.
    if rows > 0 then
        y = tops[2]
        local rank_face = fonts.face("display", 30 * u)
        local rank_w, gap, right_w = floor(30 * u), floor(12 * u), floor(84 * u)
        local nx = pad + rank_w + gap
        local nw = W - pad - right_w - gap - nx
        local top_s = max(1, hero.seconds or 1)
        for i = 2, rows + 1 do
            local a = authors[i]
            draw.rect(bb, pad, y, W - 2 * pad, rule)
            y = y + rule
            local rank_h = floor(30 * 1.1 * u)
            draw.text(bb, rank_face, tostring(i), pad, draw.baseline(rank_face, y + floor((row_h - rank_h) / 2), rank_h))
            local block = rname_h + floor(6 * u) + bar_h
            local by = y + floor((row_h - block) / 2)
            local name = draw.wrap(rname_face, a.name or "", nw, 1)[1] or ""
            draw.text(bb, rname_face, name, nx, draw.baseline(rname_face, by, rname_h))
            if timed(a) then
                local bw = max(floor(4 * u), floor(a.seconds / top_s * math.min(230 * u, nw)))
                draw.rect(bb, nx, by + rname_h + floor(6 * u), bw, bar_h)
                local t = format.hm(a.seconds)
                local bl = books_label(a.books)
                local rb = y + floor((row_h - time_h - books_h) / 2)
                draw.text(bb, time_face, t, W - pad - draw.width(time_face, t), draw.baseline(time_face, rb, time_h))
                draw.text(bb, books_face, bl, W - pad - draw.width(books_face, bl),
                    draw.baseline(books_face, rb + time_h, books_h), draw.gray(0x33))
            else
                local bl = books_label(a.books)
                draw.text(bb, books_face, bl, W - pad - draw.width(books_face, bl),
                    draw.baseline(books_face, y + floor((row_h - books_h) / 2), books_h), draw.gray(0x33))
            end
            y = y + row_h
        end
    end

    chrome.footer(ctx, screen.hint)
end

return screen

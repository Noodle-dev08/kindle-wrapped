--[[--
Screen 3, Top book (SCREENS.md "3 Top book", design/frames/03-top-book.png):
the most-read book's real cover with a hard shadow, title, author, and a
time / pages / days strip. UNTESTED ON DEVICE.
--]]

local blocks = require("wrapped/ui/widgets/blocks")
local chrome = require("wrapped/ui/widgets/chrome")
local cover = require("wrapped/ui/widgets/cover")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local format = require("wrapped/core/format")

local floor = math.floor

local screen = { hint = "Tap to continue →", uses_covers = true }

local function is_finished(data, book)
    for _, b in ipairs(data.library or {}) do
        if b.cover_key == book.cover_key then return true end
    end
    return false
end

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local data = ctx.data
    chrome.header(ctx, "02 · Top book", ctx.index .. " / " .. ctx.total)
    local book = data.top_books and data.top_books[1]

    local lead_face = fonts.face("serif", 24 * u)
    local lead_h = floor(24 * 1.3 * u)
    if not book then
        local tops = chrome.stack(ctx, { lead_h, floor(300 * u) })
        draw.paragraph(bb, lead_face, { "Your most-read book" }, pad, tops[1], lead_h, draw.INK, "center", W - 2 * pad)
        blocks.empty(ctx, tops[2], floor(300 * u), "Read any book for five minutes and it will show up here.")
        chrome.footer(ctx, screen.hint)
        return
    end

    -- Sizes: the cover may shrink on short screens so the strip always fits.
    local cw, ch = floor(210 * u), floor(300 * u)
    local title_face = fonts.face("display", 42 * u)
    local title_lh = floor(42 * 1.05 * u)
    local title_lines = draw.wrap(title_face, book.title or "", W - 2 * pad, 2, -floor(0.02 * 42 * u))
    local author_face = fonts.face("serif_italic", 19 * u)
    local author_h = floor(19 * 1.4 * u)
    local gap = floor(20 * u)
    local strip_h = blocks.strip_height(ctx, 30)
    local hero_h = lead_h + gap + ch + gap + #title_lines * title_lh + floor(4 * u) + author_h
    local room = ctx.H - 2 * pad - chrome.header_height(ctx) - chrome.footer_height(ctx) - strip_h - 3 * gap
    if hero_h > room then
        local shrink = (ch - (hero_h - room)) / ch
        cw, ch = floor(cw * shrink), floor(ch * shrink)
        hero_h = room
    end

    local tops = chrome.stack(ctx, { hero_h, strip_h })
    local y = tops[1]
    draw.paragraph(bb, lead_face, { "Your most-read book" }, pad, y, lead_h, draw.INK, "center", W - 2 * pad)
    y = y + lead_h + gap
    cover.draw(ctx, book, floor((W - cw) / 2), y, cw, ch, { shadow = floor(8 * u) })
    y = y + ch + gap
    for i, line in ipairs(title_lines) do
        local tw = draw.width(title_face, line, -floor(0.02 * 42 * u))
        draw.text(bb, title_face, line, floor((W - tw) / 2),
            draw.baseline(title_face, y + (i - 1) * title_lh, title_lh), draw.INK, -floor(0.02 * 42 * u))
    end
    y = y + #title_lines * title_lh + floor(4 * u)
    if book.author and book.author ~= "" then
        local alines = draw.wrap(author_face, book.author, W - 2 * pad, 1)
        draw.paragraph(bb, author_face, alines, pad, y, author_h, draw.gray(0x33), "center", W - 2 * pad)
    end

    local days = book.days or 1
    local finished = is_finished(data, book)
    blocks.strip(ctx, tops[2], {
        { value = format.hm(book.seconds or 0), label = "time spent" },
        { value = tostring(book.pages or 0), label = (book.pages == 1) and "page" or "pages" },
        { value = tostring(days), label = finished and (days == 1 and "day to finish" or "days to finish")
            or (days == 1 and "day of reading" or "days of reading") },
    }, 30, "center")

    chrome.footer(ctx, screen.hint)
end

return screen

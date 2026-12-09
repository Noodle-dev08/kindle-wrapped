--[[--
Screen 9, Share: the thanks card in gray, on the mid-gray "hot" poster. A QR
code for the phone page served by the Kindle, in a white ticket, the credits,
and two real buttons: "Save to Kindle" (PNG export) and "Done".

The server runs only while this screen is shown (enter/leave) and at most 5 minutes.
--]]

local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local json = require("wrapped/core/json")
local poster = require("wrapped/ui/poster")

local floor, max, min = math.floor, math.max, math.min

local screen = { hint = "Home" }

local function state(ctx)
    ctx.state.share = ctx.state.share or {}
    return ctx.state.share
end

--- What the phone page receives: the Wrapped result plus which covers it can fetch.
function screen.payload(data, covers)
    local out = {}
    for k, v in pairs(data) do
        if k ~= "source_signature" and k ~= "cache_version" then out[k] = v end
    end
    local available = {}
    local function mark(list)
        for _, b in ipairs(list or {}) do
            if b.cover_key and covers and covers:original(b.cover_key) then available[b.cover_key] = true end
        end
    end
    mark(data.top_books)
    mark(data.library)
    out.covers = next(available) and available or nil
    return out
end

local function start_server(ctx)
    local st = state(ctx)
    if st.server then return end
    local Server = require("wrapped/share/server")
    local srv = Server:new{
        web_dir = ctx.plugin_path .. "/web",
        fonts_dir = ctx.plugin_path .. "/assets/fonts",
        json = function() return json.encode(screen.payload(ctx.data, ctx.covers)) end,
        cover = function(key) if ctx.covers then return ctx.covers:original(key) end end,
        on_stop = function(reason)
            st.server = nil
            if reason == "timeout" then
                st.status = "stopped"
                if ctx.viewer and not ctx.viewer.closed then ctx.viewer:refresh("ui") end
            end
        end,
    }
    local url, err = srv:start()
    if url then
        st.server, st.url, st.status = srv, url, "on"
    else
        st.status, st.error = "error", err
    end
end

--- Starts sharing, turning Wi-Fi on first if needed (KOReader asks the user as configured).
local function share(ctx)
    local st = state(ctx)
    local NetworkMgr = require("ui/network/manager")
    if NetworkMgr:isConnected() then
        start_server(ctx)
        return
    end
    st.status = "offline"
    NetworkMgr:runWhenConnected(function()
        if ctx.viewer and ctx.viewer.closed then return end
        start_server(ctx)
        if ctx.viewer then ctx.viewer:refresh("full") end
    end)
end

function screen.enter(ctx)
    local ok, err = pcall(share, ctx)
    if not ok then
        local st = state(ctx)
        st.status, st.error = "error", tostring(err)
    end
end

function screen.leave(ctx)
    local st = state(ctx)
    if st.server then st.server:stop("left") end
    st.server = nil
end

--- QR modules straight into the screen buffer (ffi/qrencode, as KOReader's QRWidget).
local function draw_qr(bb, text, x, y, size)
    local ok, grid = require("ffi/qrencode").qrcode(text)
    if not ok or not grid then return false end
    local n = #grid
    local m = floor(size / n)
    local off = floor((size - m * n) / 2)
    for gx, col in ipairs(grid) do
        for gy, v in ipairs(col) do
            if v > 0 then draw.rect(bb, x + off + (gx - 1) * m, y + off + (gy - 1) * m, m, m) end
        end
    end
    return true
end

local function credits(ctx)
    local b = ctx.branding or {}
    local list = {}
    if b.display_name and b.display_name ~= "" then list[#list + 1] = { "Made by", b.display_name } end
    if b.instagram and b.instagram ~= "" then list[#list + 1] = { "Instagram", "@" .. b.instagram } end
    if b.github and b.github ~= "" then list[#list + 1] = { "GitHub", b.github } end
    return list
end

--- The thanks card's poster: big title, QR ticket, credits, two ticket buttons.
function screen.paint(ctx)
    local st = state(ctx)
    local area = poster.frame(ctx, "hot", "08 · Share", function(bb, S, m)
        poster.halftone(bb, ctx.W - floor(200 * S), 0, floor(200 * S), floor(170 * S), floor(9 * S), m.dots, "tr")
    end)
    local bb, S, m = ctx.bb, area.S, area.m
    local avail = area.w

    local words = ctx.export and { { "That was", false }, { "your year", false }, { "in books.", true } }
        or { { "Your Wrapped", false }, { "is ready.", true } }
    local sub_face = fonts.face("serif", 17 * S)
    local sub_lh = floor(24 * S)
    local sub = ctx.export and "Made on a Kindle with Kindle Wrapped, from KOReader's own reading statistics."
        or "Scan this with your phone to save your story and post cards."
    local sub_lines = draw.wrap(sub_face, sub, avail, 3)

    local lw = floor(2 * S)
    local qr_inner, qr_pad = floor(117 * S), floor(8 * S)
    local qr_box = qr_inner + 2 * qr_pad + 2 * lw
    local lface, vface = fonts.face("sans", 12 * S), fonts.face("sans_bold", 16 * S)
    local lh, vh = floor(12 * 1.4 * S), floor(16 * 1.3 * S)
    local credit_h = max(1, floor(1.5 * S)) + floor(10 * S) + lh + vh
    local btn_h = floor(40 * S)
    local others = ctx.export and credit_h or (qr_box + credit_h + btn_h)
    local n_gaps = ctx.export and 1 or 3

    -- Title size: as large as the width and the space left allow.
    local size = (ctx.export and 74 or 60) * S
    local widest = 0
    for _, t in ipairs(words) do
        widest = max(widest, draw.width(fonts.face("display", size), t[1], poster.track(size, -0.03)))
    end
    if widest > avail - floor(6 * S) then size = size * (avail - floor(6 * S)) / widest end
    local text_rest = floor(14 * S) + #sub_lines * sub_lh
    size = floor(min(size, (area.bottom - area.top - text_rest - others - n_gaps * floor(14 * S)) / (#words * 1.08)))
    local title_h = floor(#words * size * 1.08)
    local text_h = title_h + text_rest

    local tops = poster.stack(area, ctx.export and { text_h, credit_h } or { text_h, qr_box, credit_h, btn_h })

    -- Title: the last line italic with a white hard shadow, a star beside line 2.
    local tr = poster.track(size, -0.03)
    for i, t in ipairs(words) do
        local base = tops[1] + floor(size * 0.82) + floor((i - 1) * size * 1.08)
        local face = fonts.face(t[2] and "display_black_italic" or "display", size)
        if t[2] then
            poster.shadow_text(bb, face, t[1], area.x, base, draw.INK, draw.PAPER, floor(5 * S), tr)
        else
            draw.text(bb, face, t[1], area.x, base, draw.INK, tr)
        end
    end
    local line2 = words[#words - 1][1]
    local w2 = draw.width(fonts.face("display", size), line2, tr)
    local room = avail - w2
    if room > 40 * S then
        local sx = area.x + w2 + floor(min(room / 2, 34 * S))
        poster.star(bb, sx, tops[1] + floor(size * (#words - 1.55)), 3 * S, draw.PAPER, draw.INK)
    end
    poster.lines(bb, sub_face, sub_lines, area.x, tops[1] + title_h + floor(14 * S) + floor(17 * S), sub_lh, draw.INK)

    local credit_top = ctx.export and tops[2] or tops[3]
    if not ctx.export then
        -- QR in a white ticket (its quiet zone), or a status box in its place, with a note beside it.
        local y = tops[2]
        poster.ticket(ctx, area.x, y, qr_box, qr_box, draw.PAPER, draw.INK, draw.INK)
        local inner_x, inner_y = area.x + lw + qr_pad, y + lw + qr_pad
        local note
        if st.status == "on" and st.url and draw_qr(bb, st.url, inner_x, inner_y, qr_inner) then
            note = "Your phone must be on the same Wi-Fi as your Kindle. The code stops working when you leave this screen."
        else
            draw.dither(bb, inner_x, inner_y, qr_inner, qr_inner)
            local label_face = fonts.face("sans_bold", 13 * S)
            local label = ({ offline = "Wi-Fi is off", stopped = "Sharing stopped", error = "Could not share" })[st.status]
                or "Starting…"
            local w = draw.width(label_face, label)
            local h = floor(26 * S)
            local bx = inner_x + floor((qr_inner - w) / 2)
            draw.rect(bb, bx - floor(8 * S), inner_y + floor((qr_inner - h) / 2), w + floor(16 * S), h, draw.PAPER)
            draw.text(bb, label_face, label, bx, draw.baseline(label_face, inner_y + floor((qr_inner - h) / 2), h))
            note = ({
                offline = "Tap the box to turn on Wi-Fi. Your phone must be on the same network.",
                stopped = "Sharing stops after 5 minutes. Tap the box to start again.",
                error = "Tap the box to try again. " .. (st.error or ""),
            })[st.status] or "Getting the code ready."
        end
        st.qr_rect = { x = area.x, y = y, w = qr_box, h = qr_box }
        local note_face = fonts.face("sans", 12 * S)
        local note_lh = floor(12 * 1.5 * S)
        local nx = area.x + qr_box + floor(20 * S)
        local nw = area.x + avail - nx
        local lines = draw.wrap(note_face, note, nw, 8)
        poster.lines(bb, note_face, lines, nx, y + floor((qr_box - #lines * note_lh) / 2) + floor(12 * S),
            note_lh, draw.INK)
    end

    -- Credits under a rule
    local y = credit_top
    draw.rect(bb, area.x, y, avail, max(1, floor(1.5 * S)), draw.INK)
    local x = area.x
    local cy = y + max(1, floor(1.5 * S)) + floor(10 * S)
    for _, c in ipairs(credits(ctx)) do
        draw.text(bb, lface, c[1], x, draw.baseline(lface, cy, lh), m.soft)
        draw.text(bb, vface, c[2], x, draw.baseline(vface, cy + lh, vh), draw.INK)
        x = x + max(draw.width(lface, c[1]), draw.width(vface, c[2])) + floor(20 * S)
    end

    if not ctx.export then
        -- Two real buttons, as tickets: "Save to Kindle" in ink, "Done" in white.
        y = tops[4]
        local gap = floor(14 * S)
        local bw = floor((avail - gap - floor(4 * S)) / 2)
        local face = fonts.face("sans_bold", 15 * S)
        local function button(bx, label, solid)
            poster.ticket(ctx, bx, y, bw, btn_h - floor(4 * S), solid and draw.INK or draw.PAPER, draw.INK,
                solid and draw.PAPER or draw.INK)
            local w = draw.width(face, label)
            draw.text(bb, face, label, bx + floor((bw - w) / 2), draw.baseline(face, y, btn_h - floor(4 * S)),
                solid and draw.PAPER or draw.INK)
        end
        button(area.x, "Save to Kindle", true)
        button(area.x + bw + gap, "Done", false)
        st.save_rect = { x = area.x, y = y, w = bw, h = btn_h }
        st.done_rect = { x = area.x + bw + gap, y = y, w = bw, h = btn_h }
    end

    chrome.footer(ctx, screen.hint, false)
end

--- "Save to Kindle". Drawing nine screens and writing nine PNGs takes several seconds
--- on the device, with the screen frozen: say so first, then show the result until it
--- is tapped away (a 3 second toast was easy to miss).
function screen.save(ctx)
    local st = state(ctx)
    if st.saving then return end
    st.saving = true
    local UIManager = require("ui/uimanager")
    local InfoMessage = require("ui/widget/infomessage")
    local viewer = ctx.viewer
    local msg = InfoMessage:new{ text = "Saving your Wrapped as pictures on this Kindle…\nThis takes a few seconds." }
    UIManager:show(msg)
    UIManager:forceRePaint()
    UIManager:nextTick(function()
        local ok, dir, n = pcall(require("wrapped/ui/export").run, viewer)
        UIManager:close(msg)
        st.saving = false
        local text
        if ok and dir and n > 0 then
            text = screen.saved_message(dir, n)
        else
            text = "Could not save the pictures.\n\n" .. tostring(ok and (n == 0 and "No screen could be drawn." or n) or dir)
        end
        UIManager:show(InfoMessage:new{ text = text })
        -- Taps made while saving arrive now: do not let them turn the page or close.
        if viewer and not viewer.closed then viewer:blockInput(0.6) end
    end)
end

--- "Saved 9 pictures to koreader/wrapped/exports/2026. ..." (the path from the KOReader folder,
--- which is what people see when the Kindle is plugged into a computer).
function screen.saved_message(dir, n)
    local shown = dir:match("(koreader/.*)$") or dir
    return string.format("Saved %d pictures to\n%s\n\nConnect your Kindle to a computer to copy them.", n, shown)
end

local function inside(r, x, y) return r and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end

function screen.tap(ctx, x, y)
    local st = state(ctx)
    if inside(st.save_rect, x, y) then
        screen.save(ctx)
        return true
    end
    if inside(st.done_rect, x, y) then
        ctx.viewer:onClose()
        return true
    end
    if inside(st.qr_rect, x, y) and st.status ~= "on" then
        st.status, st.error = nil, nil
        screen.enter(ctx)
        ctx.viewer:refresh("ui")
        return true
    end
    return false
end

return screen

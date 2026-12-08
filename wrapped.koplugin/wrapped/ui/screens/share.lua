--[[--
Screen 9, Share (SCREENS.md "9 Share", design/frames/09-share.png):
a QR code for the phone page served by the Kindle, the credits, and two real
buttons: "Save to Kindle" (PNG export) and "Done". UNTESTED ON DEVICE.

The server runs only while this screen is shown (enter/leave) and at most 5 minutes.
--]]

local chrome = require("wrapped/ui/widgets/chrome")
local draw = require("wrapped/ui/draw")
local fonts = require("wrapped/ui/fonts")
local json = require("wrapped/core/json")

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

function screen.paint(ctx)
    local bb, u, pad, W = ctx.bb, ctx.u, ctx.pad, ctx.W
    local st = state(ctx)
    chrome.header(ctx, "08 · Share", ctx.index .. " / " .. ctx.total)
    local avail = W - 2 * pad

    local title_face = fonts.face("display", 44 * u)
    local title_lh = floor(44 * 1.02 * u)
    local title = ctx.export and "That was your year in books." or "Your Wrapped is ready."
    local title_lines = draw.wrap(title_face, title, avail, 2, -floor(0.03 * 44 * u))
    local sub_face = fonts.face("serif", 18 * u)
    local sub_lh = floor(18 * 1.4 * u)
    local sub = ctx.export and "Made on a Kindle with Kindle Wrapped, from KOReader's own reading statistics."
        or "Scan this with your phone to save your story cards to your camera roll."
    local sub_lines = draw.wrap(sub_face, sub, avail, 3)
    local text_h = #title_lines * title_lh + floor(10 * u) + #sub_lines * sub_lh

    local qr_inner, qr_pad, qr_border = floor(175 * u), floor(10 * u), floor(3 * u)
    local qr_box = qr_inner + 2 * qr_pad + 2 * qr_border
    local credit_h = floor(2 * u) + floor(12 * u) + floor(12 * 1.4 * u) + floor(16 * 1.3 * u)
    local btn_h = floor(54 * u)

    local blocks = ctx.export and { text_h, credit_h } or { text_h, qr_box, credit_h, btn_h }
    local tops = chrome.stack(ctx, blocks)

    local y = tops[1]
    for i, line in ipairs(title_lines) do
        draw.text(bb, title_face, line, pad, draw.baseline(title_face, y + (i - 1) * title_lh, title_lh),
            draw.INK, -floor(0.03 * 44 * u))
    end
    draw.paragraph(bb, sub_face, sub_lines, pad, y + #title_lines * title_lh + floor(10 * u), sub_lh, draw.gray(0x33))

    local credit_top = ctx.export and tops[2] or tops[3]
    if not ctx.export then
        -- QR block (or a status box in its place) with a note beside it.
        y = tops[2]
        draw.outline(bb, pad, y, qr_box, qr_box, qr_border)
        local inner_x, inner_y = pad + qr_border + qr_pad, y + qr_border + qr_pad
        local note
        if st.status == "on" and st.url and draw_qr(bb, st.url, inner_x, inner_y, qr_inner) then
            note = "Your phone must be on the same Wi-Fi as your Kindle. The code stops working when you leave this screen."
        else
            draw.dither(bb, inner_x, inner_y, qr_inner, qr_inner)
            local label_face = fonts.face("sans_bold", 15 * u)
            local label = ({ offline = "Wi-Fi is off", stopped = "Sharing stopped", error = "Could not share" })[st.status]
                or "Starting…"
            local lw = draw.width(label_face, label)
            local lh = floor(15 * 2 * u)
            draw.rect(bb, inner_x + floor((qr_inner - lw) / 2) - floor(8 * u), inner_y + floor((qr_inner - lh) / 2),
                lw + floor(16 * u), lh, draw.PAPER)
            draw.text(bb, label_face, label, inner_x + floor((qr_inner - lw) / 2),
                draw.baseline(label_face, inner_y + floor((qr_inner - lh) / 2), lh))
            note = ({
                offline = "Tap the box to turn on Wi-Fi. Your phone must be on the same network.",
                stopped = "Sharing stops after 5 minutes. Tap the box to start again.",
                error = "Tap the box to try again. " .. (st.error or ""),
            })[st.status] or "Getting the code ready."
        end
        st.qr_rect = { x = pad, y = y, w = qr_box, h = qr_box }
        local note_face = fonts.face("sans", 13 * u)
        local note_lh = floor(13 * 1.5 * u)
        local nx = pad + qr_box + floor(22 * u)
        local nw = min(W - pad - nx, floor(160 * u))
        local lines = draw.wrap(note_face, note, nw, 7)
        draw.paragraph(bb, note_face, lines, nx, y + floor((qr_box - #lines * note_lh) / 2), note_lh, draw.gray(0x33))
    end

    -- Credits under a 2 px rule
    y = credit_top
    draw.rect(bb, pad, y, avail, floor(2 * u))
    local lface, vface = fonts.face("sans", 12 * u), fonts.face("sans_bold", 16 * u)
    local lh, vh = floor(12 * 1.4 * u), floor(16 * 1.3 * u)
    local x = pad
    for _, c in ipairs(credits(ctx)) do
        local cy = y + floor(2 * u) + floor(12 * u)
        draw.text(bb, lface, c[1], x, draw.baseline(lface, cy, lh), draw.gray(0x33))
        draw.text(bb, vface, c[2], x, draw.baseline(vface, cy + lh, vh))
        x = x + max(draw.width(lface, c[1]), draw.width(vface, c[2])) + floor(28 * u)
    end

    if not ctx.export then
        -- Two real buttons
        y = tops[4]
        local gap = floor(14 * u)
        local bw = floor((avail - gap) / 2)
        local face = fonts.face("sans_bold", 16 * u)
        local function button(bx, label, solid)
            if solid then draw.rect(bb, bx, y, bw, btn_h) else draw.outline(bb, bx, y, bw, btn_h, floor(3 * u)) end
            local w = draw.width(face, label)
            draw.text(bb, face, label, bx + floor((bw - w) / 2), draw.baseline(face, y, btn_h),
                solid and draw.PAPER or draw.INK)
        end
        button(pad, "Save to Kindle", true)
        button(pad + bw + gap, "Done", false)
        st.save_rect = { x = pad, y = y, w = bw, h = btn_h }
        st.done_rect = { x = pad + bw + gap, y = y, w = bw, h = btn_h }
    end

    chrome.footer(ctx, screen.hint, false)
end

local function inside(r, x, y) return r and x >= r.x and x < r.x + r.w and y >= r.y and y < r.y + r.h end

function screen.tap(ctx, x, y)
    local st = state(ctx)
    if inside(st.save_rect, x, y) then
        local ok, dir, n = pcall(require("wrapped/ui/export").run, ctx.viewer)
        if ok and dir then
            ctx.viewer:toast(string.format("Saved %d screens to %s", n, dir))
        else
            ctx.viewer:toast("Could not save: " .. tostring(ok and n or dir))
        end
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

local palette = require("wrapped/core/palette")

return function(t)
    t.test("palette: hex helpers", function()
        t.eq(palette.gray(0xB4), 0xB4B4B4)
        t.eq({ palette.rgb(0xFF5CAD) }, { 255, 92, 173 })
        -- 0.5 * 255 = 127.5, rounded up to 128 = 0x80
        t.eq(palette.mix(0xFFFFFF, 0x000000, 0.5), 0x808080)
        -- Card ink over Hot Pink at 16%: r 17*.16 + 255*.84 = 216.9 -> 217 (0xD9),
        -- g 17*.16 + 92*.84 = 80 (0x50), b 17*.16 + 173*.84 = 148.04 -> 148 (0x94)
        t.eq(palette.mix(0x111111, 0xFF5CAD, 0.16), 0xD95094)
        -- Hot Pink in gray: .299*255 + .587*92 + .114*173 = 149.97 -> 150 = 0x96 (poster.lua's note)
        t.eq(palette.luma(0xFF5CAD), 0x96)
        t.near(palette.contrast(0x000000, 0xFFFFFF), 21, 1e-9)
    end)

    t.test("palette: gray mode keeps the hand-tuned grays", function()
        local m = palette.get("gray").moods
        t.eq(m.hot.bg, 0xB4B4B4)
        t.eq(m.night.bg, 0x1E1E1E)
        t.eq(m.blush.bg, 0xDCDCDC)
        t.eq(m.paper.shadow, 0xA0A0A0)
        t.eq(palette.get(nil), palette.GRAY)
        -- Every gray colour really is gray (r = g = b).
        local function check(c)
            local r, g, b = palette.rgb(c)
            t.ok(r == g and g == b, string.format("gray %06X", c))
        end
        for _, mood in pairs(m) do for _, c in pairs(mood) do check(c) end end
        for _, c in pairs(palette.GRAY.tones) do
            if type(c) == "table" then for _, v in ipairs(c) do check(v) end else check(c) end
        end
    end)

    t.test("palette: both palettes name the same colours", function()
        for name, mood in pairs(palette.GRAY.moods) do
            for key in pairs(mood) do t.ok(palette.COLOR.moods[name][key], name .. "." .. key) end
        end
        for key, v in pairs(palette.GRAY.tones) do
            local c = palette.COLOR.tones[key]
            t.ok(c ~= nil, "tone " .. key)
            if type(v) == "table" then t.eq(#c, #v) end
        end
    end)

    t.test("palette: colour moods keep text readable", function()
        for name, m in pairs(palette.COLOR.moods) do
            -- Main text: WCAG AA for body text (4.5); secondary text: AA large (3).
            t.ok(palette.contrast(m.fg, m.bg) >= 4.5, name .. " fg on bg")
            t.ok(palette.contrast(m.soft, m.bg) >= 3, name .. " soft on bg")
        end
    end)

    t.test("palette: small text stays neutral in colour", function()
        for name, m in pairs(palette.COLOR.moods) do
            for _, key in ipairs({ "fg", "soft" }) do
                local r, g, b = palette.rgb(m[key])
                t.ok(r == g and g == b, name .. "." .. key .. " is black, white or gray")
            end
        end
    end)
end

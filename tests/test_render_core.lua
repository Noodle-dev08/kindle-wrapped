-- Pure helpers used by the screens: JSON encoding, word wrap, dither mask.
return function(t)
    local json = require("wrapped/core/json")
    local textwrap = require("wrapped/core/textwrap")
    local dither = require("wrapped/core/dither")

    t.test("json: scalars, escaping, sorted keys, arrays", function()
        t.eq(json.encode({ b = 1, a = { 1, 2.5, "x" }, c = true }), '{"a":[1,2.5,"x"],"b":1,"c":true}')
        t.eq(json.encode('he said "hi"\n\\'), '"he said \\"hi\\"\\n\\\\"')
        t.eq(json.encode("Brontë"), '"Brontë"', "UTF-8 passes through")
        t.eq(json.encode({}), "[]")
        t.eq(json.encode({ { date = "2026-01-01", seconds = 60 } }), '[{"date":"2026-01-01","seconds":60}]')
        t.eq(json.encode(1796762677), "1796762677", "big integers stay integers")
        t.eq(json.encode(0 / 0), "null")
        t.raises(function() json.encode(print) end, "cannot encode")
    end)

    t.test("json: sparse tables become objects", function()
        t.eq(json.encode({ [1] = "a", [3] = "c" }), '{"1":"a","3":"c"}')
    end)

    local function measure(s) return #s end     -- 1 px per byte

    t.test("wrap: UTF-8 code points", function()
        t.eq(textwrap.codepoint("A"), 65)
        t.eq(textwrap.codepoint("\194\183"), 0xB7)          -- middle dot ·
        t.eq(textwrap.codepoint("\226\134\146"), 0x2192)    -- arrow →
        t.eq(textwrap.codepoint("\240\159\147\150"), 0x1F4D6)   -- open book emoji
    end)

    t.test("wrap: greedy lines within width", function()
        t.eq(textwrap.wrap("Every page you turned this year", 15, measure),
            { "Every page you", "turned this", "year" })
        t.eq(textwrap.wrap("", 10, measure), {})
        t.eq(textwrap.wrap("Supercalifragilistic word", 10, measure), { "Supercalifragilistic", "word" })
    end)

    t.test("wrap: max_lines adds an ellipsis", function()
        local lines = textwrap.wrap("The Strange Case of Dr Jekyll and Mr Hyde", 12, measure, 2)
        t.eq(#lines, 2)
        t.eq(lines[1], "The Strange")
        t.ok(lines[2]:sub(-3) == "…" and measure(lines[2]) <= 12, "ellipsis fits: " .. lines[2])
        -- 12 px minus the 3-byte ellipsis leaves 9: "Case of Dr" is 10, so one letter goes.
        t.eq(lines[2], "Case of D…")
        -- The last line keeps as many letters as fit, not just whole words.
        t.eq(textwrap.wrap("The Brothers Karamazov", 18, measure, 1), { "The Brothers Ka…" })
        -- 12 - 3 leaves 9 bytes: "Dracula, " fits, and the trailing ", " is dropped.
        t.eq(textwrap.wrap("Dracula, or the Undead", 12, measure, 1), { "Dracula…" })
    end)

    t.test("dither: device tile has 40 to 50 percent ink", function()
        local m = dither.mask(8)
        local cov = dither.coverage(m)
        t.ok(cov >= 0.40 and cov <= 0.50, "coverage " .. cov)
        t.eq(#m, 8)
        t.eq(m[1][1], false, "corners are paper")
        t.eq(m[4][4], true, "center is ink")
    end)
end

-- Title-page detection (core/covercheck.lua) on synthetic pictures.
local covercheck = require("wrapped/core/covercheck")

return function(t)
    local W, H = 600, 900

    -- A title page: white sheet, black lines of type, a neutral dark band at the bottom.
    local function title_page(x, y)
        if y > H * 0.7 then return 34, 34, 34 end
        if y % 60 < 8 and x > 100 and x < 500 then return 10, 10, 10 end
        return 255, 255, 255
    end
    -- A pale real cover: mostly white, with a 7% pale-blue drawing (like the real case).
    local function pale_cover(x, y)
        if x < W * 0.27 and y < H * 0.27 then return 150, 175, 215 end
        return 250, 250, 248
    end
    -- A dark black-and-white photo cover: gray, but not paper-white.
    local function dark_photo(x, y) local v = (x + y) % 120 return v, v, v end
    -- A colorful cover.
    local function colorful(x, y) return (x * 7) % 256, (y * 3) % 256, 90 end

    t.test("a gray title page on white is a title page", function()
        local is, cf, wf = covercheck.title_page(title_page, W, H)
        t.eq(is, true)
        t.eq(cf, 0)
        t.ok(wf >= 0.3, "white fraction " .. wf)
    end)

    t.test("a pale cover with a little color is kept", function()
        local is, cf = covercheck.title_page(pale_cover, W, H)
        t.eq(is, false)
        -- Sample centers (i + 0.5) * W / 64 fall below 0.27 W for i + 0.5 < 17.28,
        -- so i = 0..16: 17 columns, and likewise 17 rows -> 289 / 4096 = 0.0706.
        t.eq(cf, 17 * 17 / 4096)
    end)

    t.test("dark gray and colorful covers are kept", function()
        t.eq((covercheck.title_page(dark_photo, W, H)), false)
        t.eq((covercheck.title_page(colorful, W, H)), false)
    end)

    t.test("no size means no decision", function()
        t.eq((covercheck.title_page(title_page, 0, 0)), false)
    end)
end

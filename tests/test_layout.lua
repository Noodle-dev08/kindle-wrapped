-- core/layout.lua: the cover wall for every N named in PROJECT.md section 11,
-- in mockup units and at Paperwhite 4 size, plus bars and heatmap geometry.
return function(t)
    local layout = require("wrapped/core/layout")

    local MOCKUP = { x = 40, y = 150, w = 456, h = 440 }   -- area from SCREENS.md section 8
    local DEVICE = { x = 80, y = 300, w = 912, h = 880 }   -- the same area on 1072x1448

    local function check_wall(n, area, unit)
        local wall = layout.cover_wall(n, area, unit)
        t.eq(#wall.cells, n, "N=" .. n .. " every book gets a cell")
        t.ok(wall.w >= 1, "N=" .. n .. " positive width")
        t.eq(wall.h, math.floor(wall.w * 1.5), "N=" .. n .. " 2:3 cells")
        t.ok(wall.w <= 120 * unit, "N=" .. n .. " capped width")
        for i, c in ipairs(wall.cells) do
            t.ok(c.x >= area.x and c.y >= area.y and c.x + c.w <= area.x + area.w
                and c.y + c.h <= area.y + area.h, "N=" .. n .. " cell " .. i .. " inside the area (never scrolls)")
        end
        for i = 1, n do                        -- no two cells overlap
            local a = wall.cells[i]
            for j = i + 1, n do
                local b = wall.cells[j]
                local apart = a.x + a.w <= b.x or b.x + b.w <= a.x or a.y + a.h <= b.y or b.y + b.h <= a.y
                if not apart then error("N=" .. n .. " cells " .. i .. " and " .. j .. " overlap") end
            end
        end
        return wall
    end

    t.test("cover wall holds every N on one screen", function()
        for _, n in ipairs({ 1, 2, 7, 11, 24, 25, 60, 61, 100, 150, 200, 201, 500 }) do
            check_wall(n, MOCKUP, 1)
            check_wall(n, DEVICE, 2)
        end
    end)

    t.test("cover wall matches the mockup: 11 books = 4x3, 100 books = 13x8", function()
        local w11 = layout.cover_wall(11, MOCKUP, 1)
        t.eq({ w11.cols, w11.rows, w11.w, w11.gap }, { 4, 3, 93, 10 })  -- min(106.5, 93.3, 120)
        local w100 = layout.cover_wall(100, MOCKUP, 1)
        t.eq({ w100.cols, w100.rows, w100.gap }, { 13, 8, 3 })
        t.eq(w100.w, 32)                                                -- floor((456 - 36) / 13)
    end)

    t.test("cover wall: one book is capped at 120 mockup px and centered", function()
        local w = layout.cover_wall(1, MOCKUP, 1)
        t.eq({ w.w, w.h }, { 120, 180 })
        t.eq(w.cells[1], { x = 40 + 168, y = 150 + 130, w = 120, h = 180 })
        t.eq(layout.cover_wall(0, MOCKUP, 1).cells, {})
    end)

    t.test("cover wall: when the 120 px cap ties, more columns win (3 books = one row)", function()
        -- c=2: min(223, 293, 120) = 120; c=3: min((456-20)/3 = 145.3, 440*2/3, 120) = 120 -> tie -> 3
        local w = layout.cover_wall(3, MOCKUP, 1)
        t.eq({ w.cols, w.rows, w.w }, { 3, 1, 120 })
        t.eq(w.cells[1].x, 40 + math.floor((456 - (3 * 120 + 2 * 10)) / 2))   -- centered: 40 + 38
    end)

    t.test("cover wall: last row is left-aligned, gaps shrink with N", function()
        local w = layout.cover_wall(11, MOCKUP, 1)
        t.eq(w.cells[9].x, w.cells[1].x)      -- row 3 starts at column 1
        t.eq(layout.wall_gap(24), 10)
        t.eq(layout.wall_gap(25), 5)
        t.eq(layout.wall_gap(61), 3)
        t.eq(layout.wall_gap(201), 2)
    end)

    t.test("bar heights: max is full height, small non-zero stays visible", function()
        local h, top = layout.bar_heights({ 0, 50, 100, 1 }, 300, 4)
        t.eq(h, { 0, 150, 300, 4 })
        t.eq(top, 3)
        local z, ztop = layout.bar_heights({ 0, 0 }, 300)
        t.eq(z, { 0, 0 })
        t.eq(ztop, nil)
        local _, first = layout.bar_heights({ 5, 9, 9 }, 10)
        t.eq(first, 2, "first maximum wins")
    end)

    t.test("heatmap grid: Jan 1 2026 is a Thursday, 53 weeks", function()
        local g = layout.heatmap_grid(2026)
        t.eq(g.cols, 53)                                   -- ceil((4 + 365) / 7)
        t.eq(g.cells["2026-01-01"], { col = 0, row = 4 })
        t.eq(g.cells["2026-01-04"], { col = 1, row = 0 })  -- first Sunday starts week 2
        t.eq(g.cells["2026-12-31"], { col = 52, row = 4 })
        t.eq(g.month_cols[1], 0)
        t.eq(g.month_cols[3], 9)                           -- Mar 1 2026: slot 4 + 59 = 63 -> col 9
    end)

    t.test("heatmap grid: leap year starting Saturday needs 54 columns", function()
        t.eq(layout.heatmap_grid(2028).cols, 54)           -- Jan 1 2028 is a Saturday
    end)

    t.test("heatmap cell fits the width with mockup proportions", function()
        -- mockup scale: 7 + 1.5 px cannot be whole pixels; 7 + 2 would need 475 px, so 6 + 2
        local cell, gap = layout.heatmap_cell(456, 53)
        t.ok(53 * cell + 52 * gap <= 456)
        t.eq({ cell, gap }, { 6, 2 })
        cell, gap = layout.heatmap_cell(912, 53)          -- device: exactly the mockup x2
        t.ok(53 * cell + 52 * gap <= 912)
        t.eq({ cell, gap }, { 14, 3 })
    end)

    t.test("heat levels: quartiles among read days, ties share a level", function()
        local d = {}
        for i = 1, 8 do d[i] = { date = "d" .. i, seconds = i * 100 } end
        local lv = layout.heat_levels(d)
        t.eq({ lv.d1, lv.d2, lv.d3, lv.d4, lv.d5, lv.d6, lv.d7, lv.d8 }, { 1, 1, 2, 2, 3, 3, 4, 4 })
        local one = layout.heat_levels({ { date = "x", seconds = 60 } })
        t.eq(one.x, 4, "a single read day is the darkest")
        local same = layout.heat_levels({ { date = "a", seconds = 5 }, { date = "b", seconds = 5 } })
        t.eq({ same.a, same.b }, { 4, 4 })
    end)

    t.test("cover fit: crop-to-fill and contain", function()
        -- 1466x2200 into 420x600: scale = max(420/1466, 600/2200) = 0.28649 -> 420 x 630.3
        t.eq(layout.cover_fit(1466, 2200, 420, 600), { w = 420, h = 630, x = 0, y = 15 })
        -- a landscape image in a 2:3 cell: scale = 150/481 -> 303.4 x 150, centered horizontally
        t.eq(layout.cover_fit(973, 481, 100, 150), { w = 303, h = 150, x = 101, y = 0 })
        t.eq(layout.cover_fit(200, 300, 200, 300), { w = 200, h = 300, x = 0, y = 0 })
        -- contain: scale = min(420/1466, 600/2200) = 0.27273 -> 399.8 x 600
        t.eq({ layout.contain(1466, 2200, 420, 600) }, { 400, 600 })
        t.eq({ layout.contain(78, 117, 420, 600) }, { 400, 600 })
    end)
end

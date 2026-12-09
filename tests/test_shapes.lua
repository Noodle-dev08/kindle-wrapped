local shapes = require("wrapped/core/shapes")

return function(t)
    t.test("shapes: the pixel star has 29 cells on a 9 x 9 grid", function()
        local cells, n = shapes.star_cells()
        t.eq(n, 9)
        t.eq(#cells, 1 + 1 + 3 + 5 + 9 + 5 + 3 + 1 + 1)
        t.eq(cells[1], { 4, 0 })            -- top tip, centre column
    end)

    t.test("shapes: halftone dots grow toward their corner", function()
        -- full size = gap * 0.46 * (1 * 1.4 - 0.4) = 4.6 for gap 10
        t.near(shapes.dot_radius(1, 1, "br", 10), 4.6, 1e-9)
        t.near(shapes.dot_radius(0, 0, "tl", 10), 4.6, 1e-9)
        t.eq(shapes.dot_radius(0, 0, "br", 10), 0)
        t.eq(shapes.dot_radius(0.2, 0.2, "br", 10), 0)   -- (0.2 * 1.4 - 0.4) < 0
    end)

    t.test("shapes: triangle spans", function()
        local a, b, c = { 0, 0 }, { 10, 0 }, { 0, 10 }
        local xl, xr = shapes.triangle_span(a, b, c, 5)
        t.near(xl, 0, 1e-9)
        t.near(xr, 5, 1e-9)
        t.eq(shapes.triangle_span(a, b, c, 11), nil)
    end)

    t.test("shapes: radial bar corners", function()
        local t1, t2 = shapes.radial_bar(0, 0, 0, 1, 3, 2)
        t.eq(t1, { { 1, 1 }, { 1, -1 }, { 3, -1 } })
        t.eq(t2, { { 1, 1 }, { 3, -1 }, { 3, 1 } })
    end)

    t.test("shapes: month grids", function()
        t.eq({ shapes.month_grid(2026, 1) }, { 4, 31 })    -- 1 Jan 2026 was a Thursday
        t.eq({ shapes.month_grid(2024, 2) }, { 4, 29 })    -- leap February, also a Thursday
        t.eq({ shapes.month_grid(2026, 2) }, { 0, 28 })    -- 1 Feb 2026 is a Sunday
        t.eq({ shapes.month_grid(2000, 2) }, { 2, 29 })    -- divisible by 400: leap
    end)
end

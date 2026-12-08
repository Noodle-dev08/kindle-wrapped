-- End to end: synthetic year -> real SQLite (KOReader schema) -> db -> stats -> archetype.
-- Expected values are derived independently from the generated rows in Lua.
return function(t)
    local set_tz = require("helpers/tz")
    local sqlite = require("helpers/sqlite")
    local fixture = require("helpers/fixture")
    local synthetic = require("wrapped/core/synthetic")
    local db = require("wrapped/core/db")
    local stats = require("wrapped/core/stats")
    local layout = require("wrapped/core/layout")

    local function build(data, year, now)
        local conn = sqlite.open(":memory:")
        synthetic.load(conn:query_fn(), data)
        local w = stats.build(db.collect(conn:query_fn(), year), { statuses = data.statuses, now = now })
        return w, conn
    end

    t.test("generator is deterministic for a seed", function()
        set_tz("UTC0")
        local a, b = synthetic.generate(2026), synthetic.generate(2026)
        t.eq(#a.views, #b.views)
        t.eq(a.views[1], b.views[1])
        t.eq(a.views[#a.views], b.views[#b.views])
        t.ok(#synthetic.generate(2026, { seed = 99 }).views ~= #a.views, "another seed, another year")
    end)

    t.test("full pipeline matches the generated rows", function()
        set_tz("UTC0")
        local data = synthetic.generate(2026)
        local w, conn = build(data, 2026, fixture.ts(2027, 1, 15))

        local total, per_day = 0, {}
        for _, v in ipairs(data.views) do
            total = total + v[4]
            local d = os.date("%Y-%m-%d", v[3])
            per_day[d] = (per_day[d] or 0) + v[4]
        end
        local read = 0
        for _, s in pairs(per_day) do if s >= 60 then read = read + 1 end end
        local complete = 0
        for _, st in pairs(data.statuses) do if st.status == "complete" then complete = complete + 1 end end

        t.eq(w.totals.seconds, total, "SQL sum equals Lua sum")
        t.eq(w.totals.days_read, read)
        t.eq(w.totals.books_finished, complete)
        t.eq(#w.library, complete)
        t.eq(w.streak, { days = 23, start = "2026-03-02", ["end"] = "2026-03-24" }, "the planted streak")
        t.eq(w.archetype.key, "night_owl")
        t.eq(#w.top_books, 5)
        for i = 2, 5 do t.ok(w.top_books[i - 1].seconds >= w.top_books[i].seconds, "top books sorted") end
        local hours = w.totals.seconds / 3600
        t.ok(hours > 100 and hours < 250, "believable total: " .. hours .. " h")
        local wall = layout.cover_wall(#w.library, { x = 0, y = 0, w = 912, h = 880 }, 2)
        t.eq(#wall.cells, #w.library)
        conn:close()
    end)

    t.test("co-authors are split, not merged into one name", function()
        set_tz("UTC0")
        local data = synthetic.generate(2026)
        local conn = sqlite.open(":memory:")
        synthetic.load(conn:query_fn(), data)
        local t0, t1 = require("wrapped/core/dates").year_bounds(2026)
        local all = stats.top_authors(db.books(conn:query_fn(), t0, t1), 100, 0)
        conn:close()
        local by = {}
        for _, a in ipairs(all) do by[a.name] = a end
        t.eq(by["Lloyd Osbourne"].books, 1)
        t.eq(by["Robert Louis Stevenson"].books, 3)
        t.eq(by["Robert Louis Stevenson\nLloyd Osbourne"], nil)
    end)

    t.test("until_ts stops the year early (demo of the current year)", function()
        set_tz("UTC0")
        local stop = fixture.ts(2026, 6, 1)
        local data = synthetic.generate(2026, { until_ts = stop })
        for _, v in ipairs(data.views) do
            if v[3] >= stop then error("view after until_ts at " .. v[3]) end
        end
        t.ok(#data.views > 1000)
    end)
end

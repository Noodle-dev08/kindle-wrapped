-- core/db.lua against real SQLite, on a tiny hand-written fixture whose every
-- expected number is computed by hand in the comments below.
return function(t)
    local set_tz = require("helpers/tz")
    local fixture = require("helpers/fixture")
    local db = require("wrapped/core/db")
    local dates = require("wrapped/core/dates")
    local ts = fixture.ts

    local BOOKS = {
        { id = 1, title = "Frankenstein", authors = "Mary Shelley", pages = 100 },
        { id = 2, title = "Dracula", authors = "Bram Stoker", pages = 200 },   -- re-paginated: rows say 100
        { id = 3, title = "Good Omens", authors = "Terry Pratchett\nNeil Gaiman", pages = 100 },
    }

    local function build()
        set_tz("UTC0")
        return fixture.db(BOOKS, {
            -- 2026-03-01 (Sunday), book 1, one session 22:00-22:04 = 60+120+60 = 240 s
            { 1, 1, ts(2026, 3, 1, 22, 0), 60 },
            { 1, 2, ts(2026, 3, 1, 22, 1), 120 },  -- starts exactly when the previous view ended
            { 1, 3, ts(2026, 3, 1, 22, 3), 60 },
            -- 23:30: 86 min pause > 5 min, so a new 100 s session
            { 1, 4, ts(2026, 3, 1, 23, 30), 100 },
            -- 2026-03-02, book 2: 07:00 (30 s, ends 07:00:30), 07:06 -> pause 330 s > 300: two sessions
            { 2, 1, ts(2026, 3, 2, 7, 0), 30 },
            { 2, 2, ts(2026, 3, 2, 7, 6), 30 },
            -- 2026-03-03: only 50 s
            { 1, 5, ts(2026, 3, 3, 12, 0), 50 },
            -- 2026-03-04, book 3: 13:00 (ends 13:02), 13:07 -> pause exactly 300 s: same session
            { 3, 1, ts(2026, 3, 4, 13, 0), 120 },
            { 3, 2, ts(2026, 3, 4, 13, 7), 120 },
            -- outside 2026
            { 1, 1, ts(2025, 12, 31, 23, 59), 120 },
            { 2, 1, ts(2027, 1, 1, 0, 0), 60 },
        })
    end

    t.test("years with data, newest first", function()
        local conn = build()
        t.eq(db.years(conn:query_fn()), { 2027, 2026, 2025 })
        conn:close()
    end)

    t.test("years on an empty database", function()
        set_tz("UTC0")
        local conn = fixture.db({}, {})
        t.eq(db.years(conn:query_fn()), {})
        conn:close()
    end)

    t.test("daily seconds by local date", function()
        local conn = build()
        local t0, t1 = dates.year_bounds(2026)
        t.eq(db.daily(conn:query_fn(), t0, t1), {
            { date = "2026-03-01", seconds = 340 },  -- 240 + 100
            { date = "2026-03-02", seconds = 60 },   -- 30 + 30
            { date = "2026-03-03", seconds = 50 },
            { date = "2026-03-04", seconds = 240 },
        })
        conn:close()
    end)

    t.test("hourly seconds by local start hour", function()
        local conn = build()
        local t0, t1 = dates.year_bounds(2026)
        local h = db.hourly(conn:query_fn(), t0, t1)
        t.eq(#h, 24)
        t.eq(h[8], 60)     -- 7 AM
        t.eq(h[13], 50)    -- 12 PM
        t.eq(h[14], 240)   -- 1 PM
        t.eq(h[23], 240)   -- 10 PM
        t.eq(h[24], 100)   -- 11 PM
        local sum = 0
        for i = 1, 24 do sum = sum + h[i] end
        t.eq(sum, 690)
        conn:close()
    end)

    t.test("per-book totals, pages rescaled like KOReader", function()
        local conn = build()
        local t0, t1 = dates.year_bounds(2026)
        local books = db.books(conn:query_fn(), t0, t1)
        t.eq(#books, 3)
        -- book 1: 340 + 50 s on 2 dates, pages 1-5 (the 2025 view is outside the window)
        t.eq(books[1], { id = 1, title = "Frankenstein", authors = "Mary Shelley", md5 = "md5-1",
            seconds = 390, pages = 5, days = 2, first_date = "2026-03-01", last_date = "2026-03-03" })
        t.eq(books[2].id, 3)
        t.eq(books[2].seconds, 240)
        t.eq(books[2].authors, "Terry Pratchett\nNeil Gaiman")
        -- book 2: rows recorded at 100 pages, book now has 200: old page 1 -> pages 1-2,
        -- old page 2 -> pages 3-4, so 4 distinct pages
        t.eq(books[3].id, 2)
        t.eq(books[3].pages, 4)
        conn:close()
    end)

    t.test("sessions: per book, split on pauses over 300 s", function()
        local conn = build()
        local t0, t1 = dates.year_bounds(2026)
        local s = db.sessions(conn:query_fn(), t0, t1)
        local got = {}
        for i, x in ipairs(s) do got[i] = { x.book_id, x.seconds } end
        t.eq(got, { { 1, 240 }, { 1, 100 }, { 2, 30 }, { 2, 30 }, { 1, 50 }, { 3, 240 } })
        t.eq(s[1].start, ts(2026, 3, 1, 22, 0))
        conn:close()
    end)

    t.test("catalog: last read date ever, per book", function()
        local conn = build()
        local c = db.catalog(conn:query_fn())
        t.eq(c[1].last_date, "2026-03-03")
        t.eq(c[2].last_date, "2027-01-01")
        t.eq(c[3].last_date, "2026-03-04")
        conn:close()
    end)

    t.test("time zone: local date and year window follow TZ", function()
        set_tz("UTC0")
        local late = ts(2025, 12, 31, 22, 30)   -- 22:30 UTC on Dec 31
        local conn = fixture.db({ BOOKS[1] }, { { 1, 1, late, 100 } })
        local q = conn:query_fn()
        local t0, t1 = dates.year_bounds(2026)
        t.eq(db.daily(q, t0, t1), {}, "UTC: still 2025")
        set_tz("AST-3")                         -- UTC+3: it is 01:30 on Jan 1 2026
        t0, t1 = dates.year_bounds(2026)
        t.eq(db.daily(q, t0, t1), { { date = "2026-01-01", seconds = 100 } })
        t.eq(db.hourly(q, t0, t1)[2], 100, "counted in the 1 AM hour")
        set_tz("UTC0")
        conn:close()
    end)
end

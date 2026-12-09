-- core/stats.lua: each metric on hand-computed inputs, then the full build on a SQLite fixture.
return function(t)
    local stats = require("wrapped/core/stats")
    local db = require("wrapped/core/db")
    local set_tz = require("helpers/tz")
    local fixture = require("helpers/fixture")
    local ts = fixture.ts

    local function days(list)  -- {"2026-03-01", 120, ...} -> daily rows
        local out = {}
        for i = 1, #list, 2 do out[#out + 1] = { date = list[i], seconds = list[i + 1] } end
        return out
    end

    t.test("read_days: at least 60 s counts, 59 s does not", function()
        t.eq(stats.read_days(days({ "2026-01-01", 59, "2026-01-02", 60, "2026-01-03", 900 }), 60),
            days({ "2026-01-02", 60, "2026-01-03", 900 }))
    end)

    t.test("streak: none, single day", function()
        t.eq(stats.longest_streak({}), { days = 0 })
        t.eq(stats.longest_streak(days({ "2026-05-05", 100 })),
            { days = 1, start = "2026-05-05", ["end"] = "2026-05-05" })
    end)

    t.test("streak: crosses month ends, leap day, earliest wins ties", function()
        -- 2026 is not a leap year: Feb 27, 28, Mar 1 are consecutive
        t.eq(stats.longest_streak(days({ "2026-02-27", 1, "2026-02-28", 1, "2026-03-01", 1 })).days, 3)
        -- 2028 is: Feb 28 -> Mar 1 skips Feb 29
        t.eq(stats.longest_streak(days({ "2028-02-28", 1, "2028-03-01", 1 })).days, 1)
        t.eq(stats.longest_streak(days({ "2028-02-28", 1, "2028-02-29", 1, "2028-03-01", 1 })).days, 3)
        -- two runs of 2: the first one is reported
        t.eq(stats.longest_streak(days({ "2026-01-01", 1, "2026-01-02", 1, "2026-01-10", 1, "2026-01-11", 1 })),
            { days = 2, start = "2026-01-01", ["end"] = "2026-01-02" })
    end)

    t.test("monthly, weekday, biggest day, peak hour", function()
        local d = days({ "2026-03-01", 340, "2026-03-02", 60, "2026-04-01", 100 })
        local m = stats.monthly(d)
        t.eq(m[3], 400)
        t.eq(m[4], 100)
        t.eq(#m, 12)
        local w = stats.weekday(d)   -- Mar 1 = Sunday, Mar 2 = Monday, Apr 1 = Wednesday
        t.eq(w, { 340, 60, 0, 100, 0, 0, 0 })
        t.eq(stats.biggest_day(d), { date = "2026-03-01", seconds = 340 })
        t.eq(stats.biggest_day(days({ "2026-01-01", 5, "2026-01-02", 5 })).date, "2026-01-01")
        t.eq(stats.biggest_day({}), nil)
        local h = {}
        for i = 1, 24 do h[i] = 0 end
        t.eq(stats.peak_hour(h), nil)
        h[14], h[23] = 240, 240
        t.eq(stats.peak_hour(h), 13, "ties go to the earlier hour")
    end)

    t.test("median", function()
        t.eq(stats.median({}), 0)
        t.eq(stats.median({ 240, 100, 30 }), 100)
        t.eq(stats.median({ 240, 100, 30, 30, 50, 240 }), 75)
    end)

    t.test("split_authors trims, collapses spaces, drops blanks", function()
        t.eq(stats.split_authors("  Mary   Shelley \n\nPercy Bysshe Shelley"), { "Mary Shelley", "Percy Bysshe Shelley" })
        t.eq(stats.split_authors(""), {})
        t.eq(stats.split_authors(nil), {})
        t.eq(stats.author_line("Terry Pratchett\nNeil Gaiman"), "Terry Pratchett, Neil Gaiman")
    end)

    t.test("top_authors merges spellings and credits co-authors", function()
        local books = {
            { authors = "Mary Shelley", seconds = 600 },
            { authors = "MARY SHELLEY", seconds = 400 },
            { authors = "Terry Pratchett\nNeil Gaiman", seconds = 500 },
            { authors = "neil  gaiman", seconds = 300 },
            { authors = "Bram Stoker", seconds = 200 },              -- under the 300 s minimum
            { authors = "Jane Austen\njane austen", seconds = 350 }, -- listed twice: counted once
        }
        t.eq(stats.top_authors(books, 5, 300), {
            { name = "Mary Shelley", seconds = 1000, books = 2 },
            { name = "Neil Gaiman", seconds = 800, books = 2 },
            { name = "Terry Pratchett", seconds = 500, books = 1 },
            { name = "Jane Austen", seconds = 350, books = 1 },
        })
        t.eq(#stats.top_authors(books, 2, 300), 2)
    end)

    t.test("author_books: finished books add their authors, timed or not", function()
        local books = {
            { md5 = "a", authors = "Mary Shelley", seconds = 900 },
            { md5 = "b", authors = "Bram Stoker", seconds = 100 },    -- short, but finished
            { md5 = "c", authors = "Jane Austen", seconds = 50 },     -- short, not finished
        }
        local finished = {
            { cover_key = "a", authors = "Mary Shelley" },           -- already counted
            { cover_key = "b", authors = "Bram Stoker" },
            { cover_key = "z", authors = "Kate Chopin" },            -- read outside KOReader
            { cover_key = "y", authors = "George Eliot" },
            { cover_key = "x", authors = "Kate Chopin" },
        }
        t.eq(stats.top_authors(stats.author_books(books, finished, 300), 5, 0), {
            { name = "Mary Shelley", seconds = 900, books = 1 },
            { name = "Bram Stoker", seconds = 100, books = 1 },
            { name = "Kate Chopin", seconds = 0, books = 2 },        -- more books ranks first
            { name = "George Eliot", seconds = 0, books = 1 },
        })
    end)

    t.test("top_books: minimum time, ordering, days to finish", function()
        local books = {
            { title = "B", authors = "X", md5 = "b", seconds = 900, pages = 10, first_date = "2026-01-30", last_date = "2026-02-02" },
            { title = "A", authors = "Y", md5 = "a", seconds = 900, pages = 20, first_date = "2026-05-01", last_date = "2026-05-01" },
            { title = "C", authors = "Z", md5 = "c", seconds = 299, pages = 1, first_date = "2026-06-01", last_date = "2026-06-01" },
        }
        t.eq(stats.top_books(books, 5, 300), {
            { title = "A", author = "Y", seconds = 900, pages = 20, days = 1, cover_key = "a" },
            { title = "B", author = "X", seconds = 900, pages = 10, days = 4, cover_key = "b" },
        })
    end)

    t.test("finish_date takes the earlier of status date and last read", function()
        t.eq(stats.finish_date("2026-10-27", "2026-10-20"), "2026-10-20")  -- marked complete later
        t.eq(stats.finish_date("2026-10-27", "2026-11-02"), "2026-10-27")  -- reopened after finishing
        t.eq(stats.finish_date(nil, "2026-01-05"), "2026-01-05")
        t.eq(stats.finish_date("2026-01-05", nil), "2026-01-05")
        t.eq(stats.finish_date("garbage", nil), nil)
    end)

    t.test("finished_books: complete, finished in the year, sorted by date", function()
        local catalog = {
            { title = "Late", authors = "A", md5 = "1", last_date = "2026-11-01" },
            { title = "Early", authors = "B", md5 = "2", last_date = "2026-02-01" },
            { title = "Elsewhere", authors = "C", md5 = "3", last_date = nil },        -- read outside KOReader
            { title = "LastYear", authors = "D", md5 = "4", last_date = "2025-12-30" },
            { title = "Reading", authors = "E", md5 = "5", last_date = "2026-03-01" },
            { title = "NoSidecar", authors = "F", md5 = "6", last_date = "2026-03-01" },
        }
        local statuses = {
            ["1"] = { status = "complete", modified = "2026-11-05" },
            ["2"] = { status = "complete", modified = "2026-10-27" },
            ["3"] = { status = "complete", modified = "2026-10-27" },
            ["4"] = { status = "complete", modified = "2026-01-02" },
            ["5"] = { status = "reading", modified = "2026-03-01" },
        }
        local got = {}
        for i, b in ipairs(stats.finished_books(catalog, statuses, 2026)) do got[i] = b.title .. "@" .. b.finished end
        t.eq(got, { "Early@2026-02-01", "Elsewhere@2026-10-27", "Late@2026-11-01" })
    end)

    t.test("finished_books: complete books with no statistics come from their sidecar", function()
        local catalog = { { title = "Tracked", authors = "A", md5 = "1", last_date = "2026-10-01" } }
        local statuses = {
            ["1"] = { status = "complete", modified = "2026-10-05", title = "Sidecar name ignored" },
            ["9"] = { status = "complete", modified = "2026-08-18", title = "Untracked", authors = "Z\nY" },
            ["8"] = { status = "complete", modified = "2025-12-15", title = "Last year" },
            ["7"] = { status = "reading", modified = "2026-05-01", title = "Unfinished" },
            ["6"] = { status = "complete", modified = "2026-05-01" },               -- no title: skipped
        }
        local got = stats.finished_books(catalog, statuses, 2026)
        t.eq(#got, 2)
        t.eq(got[1].title .. "|" .. got[1].author .. "|" .. got[1].cover_key .. "|" .. got[1].finished,
            "Untracked|Z, Y|9|2026-08-18")
        t.eq(got[2].title .. "@" .. got[2].finished, "Tracked@2026-10-01")   -- catalog title, D8 date
    end)

    t.test("merge_statuses: duplicates of one book merge; complete wins; earliest date", function()
        local m = stats.merge_statuses({
            { md5 = "h", status = "complete", modified = "2026-08-03", title = "Copy B" },  -- re-marked later
            { md5 = "h", status = "complete", modified = "2025-12-15" },                  -- first finished
            { md5 = "r", status = "reading", modified = "2026-02-06", title = "R" },
            { md5 = "r", status = "complete", modified = "2026-06-28" },
            { md5 = "r", status = "reading", modified = "2026-01-01" },
            { md5 = nil, status = "complete", modified = "2026-01-01", title = "no md5" },
        })
        t.eq(m.h.status .. " " .. m.h.modified .. " " .. m.h.title, "complete 2025-12-15 Copy B")
        t.eq(m.r.status .. " " .. m.r.modified .. " " .. m.r.title, "complete 2026-06-28 R")
        local n = 0
        for _ in pairs(m) do n = n + 1 end
        t.eq(n, 2)
    end)

    t.test("days_in_window: so far this year, whole past years, none for future", function()
        set_tz("UTC0")
        local now = ts(2026, 12, 9, 12, 0)
        t.eq(stats.days_in_window(2026, now), 343)   -- 334 days to Nov 30, + 9
        t.eq(stats.days_in_window(2024, now), 366)
        t.eq(stats.days_in_window(2027, now), 0)
    end)

    t.test("build: full result from a SQLite fixture", function()
        set_tz("UTC0")
        local conn = fixture.db({
            { id = 1, title = "Frankenstein", authors = "Mary Shelley", md5 = "m1", pages = 100 },
            { id = 2, title = "Dracula", authors = "Bram Stoker", md5 = "m2", pages = 200 },
            { id = 3, title = "Good Omens", authors = "Terry Pratchett\nNeil Gaiman", md5 = "m3", pages = 100 },
        }, {
            { 1, 1, ts(2026, 3, 1, 22, 0), 60 }, { 1, 2, ts(2026, 3, 1, 22, 1), 120 },
            { 1, 3, ts(2026, 3, 1, 22, 3), 60 }, { 1, 4, ts(2026, 3, 1, 23, 30), 100 },
            { 2, 1, ts(2026, 3, 2, 7, 0), 30 }, { 2, 2, ts(2026, 3, 2, 7, 6), 30 },
            { 1, 5, ts(2026, 3, 3, 12, 0), 50 },
            { 3, 1, ts(2026, 3, 4, 13, 0), 120 }, { 3, 2, ts(2026, 3, 4, 13, 7), 120 },
            { 2, 3, ts(2027, 1, 1, 0, 0), 60 },
        })
        local w = stats.build(db.collect(conn:query_fn(), 2026), {
            now = ts(2026, 12, 9, 12, 0),
            statuses = {
                m1 = { status = "complete", modified = "2026-03-05" },  -- last read 03-03 -> finished 03-03
                m2 = { status = "complete", modified = "2026-03-10" },  -- reopened in 2027 -> 03-10
                m3 = { status = "reading", modified = "2026-03-04" },
            },
            branding = { instagram = "x" },
        })
        conn:close()
        t.eq(w.year, 2026)
        t.eq(w.generated_at, "2026-12-09T12:00:00Z")
        -- 340 + 60 + 50 + 240; pages 5 + 4 (rescaled) + 2; read days: Mar 1, 2, 4 (Mar 3 had 50 s)
        t.eq(w.totals, { seconds = 690, pages = 11, books_finished = 2, days_read = 3 })
        t.eq(w.days_in_year, 365)
        t.eq(w.monthly_seconds[3], 690)
        t.eq(w.weekday_seconds, { 340, 60, 50, 240, 0, 0, 0 })
        t.eq(w.peak_hour, 13)
        t.eq(w.streak, { days = 2, start = "2026-03-01", ["end"] = "2026-03-02" })
        t.eq(w.biggest_day, { date = "2026-03-01", seconds = 340 })
        t.eq(w.sessions, { count = 6, median_seconds = 75, longest_seconds = 240 })
        t.eq(#w.top_books, 1, "only Frankenstein has 5+ minutes")
        t.eq(w.top_books[1].title, "Frankenstein")
        t.eq(w.top_books[1].days, 3)
        -- Dracula is under 5 minutes but finished, so Bram Stoker still counts, with its 60 s.
        t.eq(w.top_authors, { { name = "Mary Shelley", seconds = 390, books = 1 },
                              { name = "Bram Stoker", seconds = 60, books = 1 } })
        t.eq(#w.library, 2)
        t.eq(w.library[1].finished, "2026-03-03")
        t.eq(w.library[2].finished, "2026-03-10")
        t.eq(w.archetype.key, "getting_started")
        t.eq(w.branding.instagram, "x")
    end)

    t.test("year boundary: a streak is clipped to the year", function()
        set_tz("UTC0")
        local conn = fixture.db({ { id = 1, title = "T", authors = "A" } }, {
            { 1, 1, ts(2025, 12, 30, 20, 0), 120 }, { 1, 2, ts(2025, 12, 31, 20, 0), 120 },
            { 1, 3, ts(2026, 1, 1, 20, 0), 120 }, { 1, 4, ts(2026, 1, 2, 20, 0), 120 },
        })
        local w = stats.build(db.collect(conn:query_fn(), 2026), { now = ts(2026, 6, 1) })
        conn:close()
        t.eq(w.streak, { days = 2, start = "2026-01-01", ["end"] = "2026-01-02" })
    end)
end

-- Builds small hand-written statistics databases for tests.
local sqlite = require("helpers/sqlite")
local schema = require("wrapped/core/schema")

local fixture = {}

--- Local timestamp (in whatever TZ the test set) for a wall-clock time.
function fixture.ts(y, m, d, h, mi, s)
    return os.time({ year = y, month = m, day = d, hour = h or 0, min = mi or 0, sec = s or 0 })
end

--- New in-memory DB with KOReader's schema.
--- books: { {id=, title=, authors=, md5=, pages=}, ... }
--- views: { {book, page, start_ts, duration, total_pages?}, ... }
function fixture.db(books, views)
    local conn = sqlite.open(":memory:")
    conn:exec(schema.SQL)
    for _, b in ipairs(books or {}) do
        conn:query("INSERT INTO book (id, title, authors, md5, pages) VALUES (?, ?, ?, ?, ?)",
            b.id, b.title, b.authors or "", b.md5 or ("md5-" .. b.id), b.pages or 100)
    end
    for _, v in ipairs(views or {}) do
        conn:query("INSERT INTO page_stat_data (id_book, page, start_time, duration, total_pages) VALUES (?, ?, ?, ?, ?)",
            v[1], v[2], v[3], v[4], v[5] or 100)
    end
    return conn
end

return fixture

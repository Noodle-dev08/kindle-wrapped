-- Writes a synthetic statistics.sqlite3 (KOReader schema) and prints the Wrapped
-- summary it produces. Run from the repo root inside WSL:
--   luajit scripts/make-demo-data.lua [year] [out.sqlite3]
-- Default output: tmp/demo-statistics.sqlite3 (gitignored).
local root = (arg[0]:match("^(.*)[/\\]scripts[/\\]") or ".")
package.path = root .. "/wrapped.koplugin/?.lua;" .. root .. "/tests/?.lua;" .. package.path

local sqlite = require("helpers/sqlite")
local synthetic = require("wrapped/core/synthetic")
local db = require("wrapped/core/db")
local stats = require("wrapped/core/stats")
local format = require("wrapped/core/format")

local year = tonumber(arg[1]) or 2026
local out = arg[2] or (root .. "/tmp/demo-statistics.sqlite3")
os.execute("mkdir -p '" .. out:match("^(.*)/") .. "'")
os.remove(out)

local data = synthetic.generate(year)
local conn = sqlite.open(out)
synthetic.load(conn:query_fn(), data)
local w = stats.build(db.collect(conn:query_fn(), year), { statuses = data.statuses })
conn:close()

print(("Wrote %s: %d books, %d page views"):format(out, #data.books, #data.views))
print(("Hours %d | days read %d | finished %d | pages %d"):format(
    format.whole_hours(w.totals.seconds), w.totals.days_read, w.totals.books_finished, w.totals.pages))
print(("Streak %d days (%s to %s) | biggest day %s on %s"):format(
    w.streak.days, w.streak.start or "-", w.streak["end"] or "-",
    format.hm(w.biggest_day.seconds), w.biggest_day.date))
print(("Archetype %s (%.2f)%s: %s"):format(w.archetype.name, w.archetype.strength,
    w.archetype.runner_up and (", also " .. w.archetype.runner_up) or "", w.archetype.detail))
for i, b in ipairs(w.top_books) do print(("  #%d %s, %s: %s, %d pages, %d days"):format(
    i, b.title, b.author, format.hm(b.seconds), b.pages, b.days)) end
for i, a in ipairs(w.top_authors) do print(("  author #%d %s: %s across %s"):format(
    i, a.name, format.hm(a.seconds), format.plural(a.books, "book"))) end

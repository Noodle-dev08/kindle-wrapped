--[[--
Writes tmp/web/wrapped.json (+ real covers in tmp/web/covers/) for testing the
phone page in a desktop browser with tools/dev_server.py. Developer tool.

  luajit tools/make_json.lua demo     synthetic year (no covers: typographic ones)
  luajit tools/make_json.lua real     the owner's private stats + covers extracted
                                      from fixtures/private/Books (never in git)
--]]

local ROOT = (arg[0]:match("^(.*)/tools/make_json%.lua$")) or "."
package.path = ROOT .. "/wrapped.koplugin/?.lua;" .. ROOT .. "/tests/?.lua;" .. package.path
local MODE = arg[1] or "demo"

local db = require("wrapped/core/db")
local json = require("wrapped/core/json")
local mobi = require("wrapped/core/mobi")
local stats = require("wrapped/core/stats")
local synthetic = require("wrapped/core/synthetic")
local sqlite = require("helpers/sqlite")
local branding = dofile(ROOT .. "/wrapped.koplugin/branding.lua")
local bit = require("bit")

local OUT = ROOT .. "/tmp/web"
os.execute('mkdir -p "' .. OUT .. '/covers"')

local year = 2026
local data
if MODE == "real" then
    local conn = sqlite.open(ROOT .. "/fixtures/private/statistics.sqlite3")
    local ok, statuses = pcall(dofile, ROOT .. "/tmp/statuses.lua")
    data = stats.build(db.collect(conn:query_fn(), year), { statuses = ok and statuses or {}, branding = branding })
else
    local conn = sqlite.open(":memory:")
    local now = os.time({ year = year, month = 12, day = 31, hour = 23 })
    local gen = synthetic.generate(year, { seed = 2026, until_ts = now })
    synthetic.load(conn:query_fn(), gen)
    data = stats.build(db.collect(conn:query_fn(), year), { statuses = gen.statuses, branding = branding, now = now })
    data.demo = true
end

-- KOReader's partial MD5 (util.partialMD5), via md5sum.
local function partial_md5(path)
    local f = io.open(path, "rb")
    local parts = {}
    for i = -1, 10 do
        f:seek("set", bit.lshift(1024, 2 * i))
        local s = f:read(1024)
        if not s then break end
        parts[#parts + 1] = s
    end
    f:close()
    local tmp = OUT .. "/.pmd5"
    local o = io.open(tmp, "wb"); o:write(table.concat(parts)); o:close()
    local sum = io.popen('md5sum "' .. tmp .. '"'):read("*l"):match("^(%x+)")
    os.remove(tmp)
    return sum
end

local covers = {}
if MODE == "real" then
    local p = io.popen('find "' .. ROOT .. '/fixtures/private/Books" -name "*.mobi" 2>/dev/null')
    for path in p:lines() do
        local key = partial_md5(path)
        local bytes = mobi.cover(path)
        if bytes then
            local o = io.open(OUT .. "/covers/" .. key .. ".jpg", "wb"); o:write(bytes); o:close()
            covers[key] = true
        end
    end
    p:close()
end
local wanted = {}
for _, b in ipairs(data.top_books) do wanted[b.cover_key] = true end
for _, b in ipairs(data.library) do wanted[b.cover_key] = true end
local available = {}
for k in pairs(wanted) do if covers[k] then available[k] = true end end
data.covers = next(available) and available or nil

local f = io.open(OUT .. "/wrapped.json", "w")
f:write(json.encode(data))
f:close()
local n = 0
for _ in pairs(available) do n = n + 1 end
print(("wrote %s/wrapped.json (%s), %d real covers for the cards"):format(OUT, MODE, n))

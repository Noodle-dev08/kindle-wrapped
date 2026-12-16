-- Tiny dependency-free test runner.
--   luajit tests/run.lua            run every test file
--   luajit tests/run.lua streak     run only files whose name contains "streak"
-- Works with LuaJIT and plain Lua 5.1 to 5.4.

local root = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\]run%.lua$") or "."

-- Test files, in run order. Listed explicitly so we need no filesystem library.
local FILES = {
    "test_branding",
    "test_dates",
    "test_db",
    "test_stats",
    "test_archetype",
    "test_layout",
    "test_shapes",
    "test_palette",
    "test_synthetic",
    "test_render_core",
    "test_mobi",
    "test_covercheck",
    "test_cover_cache",
    "test_router",
    "test_syntax",
}

package.path = table.concat({
    root .. "/wrapped.koplugin/?.lua",
    root .. "/tests/?.lua",
    root .. "/?.lua",
    package.path,
}, ";")

-- Pure modules must run outside KOReader. Fail loudly if anything loaded by a
-- test pulls in a KOReader module, so the core/ui split is enforced, not hoped for.
local KOREADER_MODULES = {
    "^ui/", "^ffi/", "^apps/", "^device", "^document/", "^frontend/",
    "^gettext$", "^logger$", "^datastorage$", "^docsettings$", "^luasettings$",
    "^dispatcher$", "^util$", "^lfs$", "^libs/", "^lua%-ljsqlite3", "^socket",
}
local real_require = require
require = function(name) -- luacheck: ignore
    for _, pattern in ipairs(KOREADER_MODULES) do
        if name:match(pattern) then
            error("pure module tried to require KOReader module '" .. name .. "'", 2)
        end
    end
    return real_require(name)
end

-- Assertions ----------------------------------------------------------------

local function show(v)
    if type(v) == "string" then return string.format("%q", v) end
    if type(v) ~= "table" then return tostring(v) end
    local parts, n = {}, 0
    for k, x in pairs(v) do
        n = n + 1
        if n > 12 then parts[#parts + 1] = "..."; break end
        parts[#parts + 1] = tostring(k) .. "=" .. show(x)
    end
    return "{" .. table.concat(parts, ", ") .. "}"
end

-- Returns nil when equal, else a path describing the first difference.
local function diff(a, b, path)
    if type(a) ~= "table" or type(b) ~= "table" then
        if a == b then return nil end
        return path .. ": got " .. show(a) .. ", expected " .. show(b)
    end
    for k, v in pairs(b) do
        local d = diff(a[k], v, path .. "." .. tostring(k))
        if d then return d end
    end
    for k, v in pairs(a) do
        if b[k] == nil then return path .. "." .. tostring(k) .. ": unexpected " .. show(v) end
    end
    return nil
end

local t = { root = root }

function t.eq(actual, expected, msg)
    local d = diff(actual, expected, "value")
    if d then error((msg and msg .. ": " or "") .. d, 2) end
end

function t.near(actual, expected, eps, msg)
    eps = eps or 1e-9
    if type(actual) ~= "number" or math.abs(actual - expected) > eps then
        error((msg and msg .. ": " or "") .. "got " .. show(actual) .. ", expected " ..
            show(expected) .. " +/- " .. eps, 2)
    end
end

function t.ok(cond, msg)
    if not cond then error(msg or "expected a truthy value", 2) end
end

function t.raises(fn, pattern)
    local ok, err = pcall(fn)
    if ok then error("expected an error", 2) end
    if pattern and not tostring(err):match(pattern) then
        error("error " .. show(tostring(err)) .. " does not match " .. show(pattern), 2)
    end
end

-- Runner --------------------------------------------------------------------

local cases = {}
function t.test(name, fn) cases[#cases + 1] = { name = name, fn = fn } end

local filter = arg and arg[1]
local passed, failed = 0, 0
for _, file in ipairs(FILES) do
    if not filter or file:find(filter, 1, true) then
        cases = {}
        local ok, err = pcall(function() real_require(file)(t) end)
        if not ok then
            failed = failed + 1
            print("FAIL " .. file .. " (load): " .. tostring(err))
        end
        for _, c in ipairs(cases) do
            local ok2, err2 = pcall(c.fn)
            if ok2 then
                passed = passed + 1
            else
                failed = failed + 1
                print("FAIL " .. file .. " > " .. c.name .. "\n     " .. tostring(err2))
            end
        end
    end
end

print(string.format("\n%d passed, %d failed", passed, failed))
os.exit(failed == 0 and 0 or 1)

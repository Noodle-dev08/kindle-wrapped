-- Minimal SQLite binding for tests (LuaJIT FFI + the system libsqlite3).
-- On the Kindle the same queries go through KOReader's lua-ljsqlite3 instead;
-- both are wrapped into the one `query(sql, ...)` shape that core/db.lua expects.
local ffi = require("ffi")

ffi.cdef([[
typedef struct sqlite3 sqlite3;
typedef struct sqlite3_stmt sqlite3_stmt;
int sqlite3_open_v2(const char *filename, sqlite3 **db, int flags, const char *vfs);
int sqlite3_close(sqlite3 *db);
int sqlite3_exec(sqlite3 *db, const char *sql, void *cb, void *arg, char **errmsg);
const char *sqlite3_errmsg(sqlite3 *db);
void sqlite3_free(void *p);
int sqlite3_prepare_v2(sqlite3 *db, const char *sql, int n, sqlite3_stmt **stmt, const char **tail);
int sqlite3_step(sqlite3_stmt *stmt);
int sqlite3_finalize(sqlite3_stmt *stmt);
int sqlite3_bind_int64(sqlite3_stmt *stmt, int i, int64_t v);
int sqlite3_bind_double(sqlite3_stmt *stmt, int i, double v);
int sqlite3_bind_text(sqlite3_stmt *stmt, int i, const char *v, int n, void (*destructor)(void *));
int sqlite3_bind_null(sqlite3_stmt *stmt, int i);
int sqlite3_column_count(sqlite3_stmt *stmt);
int sqlite3_column_type(sqlite3_stmt *stmt, int i);
int64_t sqlite3_column_int64(sqlite3_stmt *stmt, int i);
double sqlite3_column_double(sqlite3_stmt *stmt, int i);
const unsigned char *sqlite3_column_text(sqlite3_stmt *stmt, int i);
const void *sqlite3_column_blob(sqlite3_stmt *stmt, int i);
int sqlite3_column_bytes(sqlite3_stmt *stmt, int i);
]])

local lib = ffi.load("libsqlite3.so.0")
local TRANSIENT = ffi.cast("void (*)(void *)", -1)
local SQLITE_ROW, SQLITE_DONE = 100, 101
local INTEGER, FLOAT, NULL = 1, 2, 5

local Conn = {}
Conn.__index = Conn

local M = {}

function M.open(path)
    local pdb = ffi.new("sqlite3*[1]")
    local flags = 0x2 + 0x4 -- READWRITE | CREATE
    if lib.sqlite3_open_v2(path or ":memory:", pdb, flags, nil) ~= 0 then
        error("cannot open " .. tostring(path))
    end
    return setmetatable({ db = pdb[0] }, Conn)
end

function Conn:close() lib.sqlite3_close(self.db) end

function Conn:exec(sql)
    local err = ffi.new("char*[1]")
    if lib.sqlite3_exec(self.db, sql, nil, nil, err) ~= 0 then
        local msg = ffi.string(err[0])
        lib.sqlite3_free(err[0])
        error("sqlite: " .. msg, 2)
    end
end

local function bind(stmt, i, v)
    if v == nil then
        lib.sqlite3_bind_null(stmt, i)
    elseif type(v) == "number" and v == math.floor(v) then
        lib.sqlite3_bind_int64(stmt, i, v)
    elseif type(v) == "number" then
        lib.sqlite3_bind_double(stmt, i, v)
    else
        local s = tostring(v)
        lib.sqlite3_bind_text(stmt, i, s, #s, TRANSIENT)
    end
end

--- Runs one statement; returns an array of rows, each an array of column values
--- (Lua numbers and strings, nil for NULL).
function Conn:query(sql, ...)
    local pstmt = ffi.new("sqlite3_stmt*[1]")
    if lib.sqlite3_prepare_v2(self.db, sql, #sql, pstmt, nil) ~= 0 then
        error("sqlite prepare: " .. ffi.string(lib.sqlite3_errmsg(self.db)) .. "\n" .. sql, 2)
    end
    local stmt = pstmt[0]
    for i = 1, select("#", ...) do bind(stmt, i, (select(i, ...))) end
    local rows, ncol = {}, lib.sqlite3_column_count(stmt)
    while true do
        local rc = lib.sqlite3_step(stmt)
        if rc == SQLITE_DONE then break end
        if rc ~= SQLITE_ROW then
            local msg = ffi.string(lib.sqlite3_errmsg(self.db))
            lib.sqlite3_finalize(stmt)
            error("sqlite step: " .. msg, 2)
        end
        local row = {}
        for c = 0, ncol - 1 do
            local ty = lib.sqlite3_column_type(stmt, c)
            if ty == INTEGER then
                row[c + 1] = tonumber(lib.sqlite3_column_int64(stmt, c))
            elseif ty == FLOAT then
                row[c + 1] = lib.sqlite3_column_double(stmt, c)
            elseif ty == 4 then  -- SQLITE_BLOB: keep embedded zero bytes
                row[c + 1] = ffi.string(lib.sqlite3_column_blob(stmt, c), lib.sqlite3_column_bytes(stmt, c))
            elseif ty ~= NULL then
                row[c + 1] = ffi.string(lib.sqlite3_column_text(stmt, c))
            end
        end
        rows[#rows + 1] = row
    end
    lib.sqlite3_finalize(stmt)
    return rows
end

--- The `query` function shape core/db.lua takes.
function Conn:query_fn()
    return function(sql, ...) return self:query(sql, ...) end
end

return M

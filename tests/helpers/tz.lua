-- Switch the process time zone mid-test. Both SQLite's 'localtime' and Lua's
-- os.date/os.time read it through libc, so one call moves both.
-- Use POSIX TZ strings ("UTC0", "AST-3" = UTC+3) so no tzdata is needed.
local ffi = require("ffi")
ffi.cdef([[
int setenv(const char *name, const char *value, int overwrite);
void tzset(void);
]])

return function(tz)
    ffi.C.setenv("TZ", tz, 1)
    ffi.C.tzset()
end

-- Checks our reading of KOReader's cover-browser cache (bookinfo_cache.sqlite3) on the
-- owner's real cache file, which never enters git: skipped when it is absent.
-- ui/covers.lua relies on: cover_bb_data = zstd(raw 8-bit pixels), size = stride * h.
return function(t)
    local path = t.root .. "/fixtures/private/koreader/settings/bookinfo_cache.sqlite3"
    local f = io.open(path, "rb")
    if not f then return end
    f:close()

    local ffi = require("ffi")
    local ok_zstd, zstd = pcall(ffi.load, "libzstd.so.1")
    if not ok_zstd then return end
    pcall(ffi.cdef, [[
        unsigned long long ZSTD_getFrameContentSize(const void *src, size_t srcSize);
        size_t ZSTD_decompress(void *dst, size_t dstCapacity, const void *src, size_t compressedSize);
        unsigned ZSTD_isError(size_t code);
    ]])
    local sqlite = require("helpers/sqlite")

    t.test("cover cache: zstd blobs decode to stride x height 8-bit pixels (private, skipped if absent)", function()
        local db = sqlite.open(path)
        local rows = db:query([[SELECT filename, cover_w, cover_h, cover_bb_type, cover_bb_stride, cover_bb_data
            FROM bookinfo WHERE has_cover = 'Y']])
        db:close()
        t.ok(#rows >= 1, "at least one cached cover")
        for _, r in ipairs(rows) do
            local name, w, h, bbtype, stride, blob = r[1], r[2], r[3], r[4], r[5], r[6]
            local want = tonumber(zstd.ZSTD_getFrameContentSize(blob, #blob))
            t.eq(want, stride * h, name .. ": frame content size")
            local buf = ffi.new("uint8_t[?]", want)
            local got = zstd.ZSTD_decompress(buf, want, blob, #blob)
            t.ok(zstd.ZSTD_isError(got) == 0, name .. ": decompresses")
            t.eq({ tonumber(got), bbtype, stride >= w }, { stride * h, 1, true }, name)
        end
        print(("      (private: %d cached covers decode correctly)"):format(#rows))
    end)
end

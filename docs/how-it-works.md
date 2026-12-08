# How Kindle Wrapped works

This file records what we learned from KOReader's source, and the design decisions made along the way (with the reason for each).
Source references point into the KOReader reference clone at `../_refs/koreader`:
tag `v2026.07.2` = commit `9192014d8b` (2026-07-31), with the `base` submodule at `6e4bc81af4`.

## 1. Where the data comes from (M0 findings)

### 1.1 Reading statistics: `koreader/settings/statistics.sqlite3`
Schema version `PRAGMA user_version = 20221111` (`plugins/statistics.koplugin/main.lua:35`). Tables (`main.lua:405-496`):

```sql
CREATE TABLE book (
  id integer PRIMARY KEY autoincrement,
  title text, authors text,            -- authors: '' when unknown, several authors separated by '\n'
  notes integer, last_open integer,    -- last_open: unix epoch seconds
  highlights integer, pages integer,   -- pages: page count in the CURRENT rendering
  series text, language text,
  md5 text,                            -- KOReader's *partial* MD5 of the file (util.partialMD5)
  total_read_time integer, total_read_pages integer);
CREATE UNIQUE INDEX book_title_authors_md5 ON book(title, authors, md5);

CREATE TABLE page_stat_data (
  id_book integer, page integer, start_time integer, duration integer, total_pages integer,
  UNIQUE (id_book, page, start_time), FOREIGN KEY(id_book) REFERENCES book(id));
CREATE INDEX page_stat_data_start_time ON page_stat_data(start_time);

CREATE TABLE numbers (number INTEGER PRIMARY KEY);   -- 1..1000, helper for the view below
CREATE VIEW page_stat AS ...                          -- page_stat_data rescaled to book.pages
```

What the columns mean in practice:
- One `page_stat_data` row = one view of one page. `start_time` is unix epoch seconds, `duration` is seconds.
- **Durations are already clamped when they are recorded** (`main.lua:2604-2620`). A page view shorter than `min_sec` (default 5 s) is dropped. A view longer than `max_sec` (default 120 s) is counted as exactly `max_sec`. The user can change both in KOReader. So all reading times are approximate and slightly *under*-count slow pages. The docs and the UI say "about".
- `page` and `total_pages` are in the rendering *at the time of reading*. Changing the font size changes the page count. The `page_stat` view rescales old rows to today's `book.pages`. **Pages read** = `count(DISTINCT page)` over `page_stat`, which is the same as KOReader's own `STATISTICS_SQL_BOOK_TOTALS_QUERY` (`main.lua:52-57`).
- KOReader groups by local date in SQL with `strftime('%Y-%m-%d', start_time, 'unixepoch', 'localtime')` (`main.lua:2789`). To cut a time window it uses `start_time BETWEEN strftime('%s', ?, 'utc') AND ...` (`main.lua:2797`) so the `start_time` index is used. We use the same tricks. Both SQLite's `localtime` and Lua's `os.date` use the device's libc time zone, so SQL and Lua agree.
- **WAL mode:** `Device:canUseWAL()` is false only on very old Kindles (`frontend/device/kindle/device.lua:927,942`). The Paperwhite 4 uses WAL, so recent reading may sit in `statistics.sqlite3-wal`. `pull-stats.ps1` copies the `-wal`/`-shm` files too. On device we open read-only alongside KOReader, which SQLite handles fine.
- SQLite from Lua: `local SQ3 = require("lua-ljsqlite3/init")`, `SQ3.open(path, "ro")` (`base/thirdparty/lua-ljsqlite3/init.lua:325-350`). The library is MIT licensed.

### 1.2 Book status: sidecar files `<book>.sdr/metadata.<ext>.lua`
- `summary.status` is one of `new`, `reading`, `abandoned`, `complete` (`frontend/apps/filemanager/filemanagermenu.lua:902`).
- `summary.modified` is a `"YYYY-MM-DD"` **string** (not a timestamp). It is written when the status changes (`frontend/apps/reader/modules/readerstatus.lua:214-215`), so for a finished book it is the date it was marked complete.
- The sidecar also stores `partial_md5_checksum` (`frontend/apps/reader/readerui.lua:497-500`), the same value as `book.md5` in the statistics DB.
- Sidecar location depends on the reader setting `document_metadata_folder`: `doc` (default, next to the book), `dir` (`koreader/docsettings/`) or `hash` (`koreader/hashdocsettings/`) (`frontend/docsettings.lua:102-130`). On the device we never look for the file ourselves; `DocSettings:open(path)` handles all three.

### 1.3 The missing link: from a stats row to a file
The statistics `book` table has **no file path**, so it cannot tell us where a book's sidecar is. The plan:
1. Read `koreader/history.lua` (`frontend/readhistory.lua:12`), which lists every opened file.
2. For each file, `DocSettings:open(file)` gives `summary` and `partial_md5_checksum`.
3. Join to `book` on `md5 = partial_md5_checksum`.
4. Fallback for books no longer in history: no status is known, so they still count for time and top books but not as "finished". This limitation is documented.

### 1.4 Covers: `koreader/settings/bookinfo_cache.sqlite3` (CoverBrowser)
`bookinfo` table (`plugins/coverbrowser.koplugin/bookinfomanager.lua:22-75`): keyed by `directory` + `filename`, with `title`, `authors` and `has_cover`. The cover is stored as a raw blitbuffer (`cover_w`, `cover_h`, `cover_bb_type`, `cover_bb_stride`) compressed with zstd in `cover_bb_data`. A row exists only for books the file browser has already shown in a cover view (mosaic or detailed list), so the cache alone cannot guarantee real covers.

The spec requires real covers everywhere: grayscale on e-ink, **color** on the phone and story cards. Placeholders are a last resort that is counted and reported. What the source shows:
- For EPUB/FB2/MOBI (the CRE engine), `document._document:getCoverPageImageData()` returns the book's **original cover image bytes** (JPEG/PNG) (`frontend/document/credocument.lua:556-567`). KOReader turns them grayscale only when it decodes them, because `Pic.color = Device:hasColorScreen()` is false on the PW4 (`frontend/ui/renderimage.lua:120`). So the raw bytes are true color.
- For PDF/DjVu the "cover" is the first page rendered to a blitbuffer (`koptinterface.lua:391`), which is grayscale on this device.

Cover plan (built in M3/M4):
1. E-ink: use `BookInfoManager:getBookInfo(filepath, true)` when CoverBrowser has a cached cover (`bookinfomanager.lua:373-396`). Otherwise open the document and use `getCoverPageImage()` (as `FileManagerBookInfo:getCoverImage` does, `filemanagerbookinfo.lua:461-490`). Then scale and save a grayscale thumbnail under `koreader/wrapped/cache/`.
2. Phone: serve the raw bytes from `getCoverPageImageData()` (color JPEG/PNG), cached under `koreader/wrapped/cache/`. PDF/DjVu fall back to a grayscale JPEG (`base/ffi/jpeg.lua:77`, `Jpeg.encodeToFile`).
3. Extraction runs lazily, one book per UI tick, after the screens are already showing placeholders. Books with no cover at all are counted and reported.

### 1.5 Platform features the later milestones rely on
| Need | KOReader piece | Where |
|---|---|---|
| QR code | `QRWidget` (uses `ffi/qrencode`) | `frontend/ui/widget/qrwidget.lua`, `qrmessage.lua` |
| PNG export | `Blitbuffer:writePNG(filename)` | `base/ffi/blitbuffer.lua:2390-2440` |
| HTTP server | `ui/message/simpletcpserver` plugged into the UI loop with `UIManager:insertZMQ` (no polling timer needed) | `plugins/httpinspector.koplugin/main.lua:96-110` |
| Wi-Fi | `NetworkMgr:isWifiOn/isConnected/runWhenConnected` | `frontend/ui/network/manager.lua:182-713` |

Not yet confirmed: how to read the device's LAN IP address (no helper in `NetworkMgr` turned up yet; to be investigated in M4).

### 1.6 Checked against the owner's real files (2026-12-09)
`pull-stats.ps1` output, inspected read-only with Python's `sqlite3` module. No personal values are recorded here.
- Device KOReader is `v2026.07.2`, the same as the reference clone. `PRAGMA user_version = 20221111` and `journal_mode = wal`. The tables, index and view match section 1.1 exactly.
- Every `duration` falls in 5..120 s, which confirms the per-page clamp.
- `document_metadata_folder = "doc"`, so sidecars sit next to the books.
- The sidecar layout matches section 1.2: `summary.status`, `summary.modified` (`YYYY-MM-DD`), `partial_md5_checksum`, `percent_finished`, `doc_path`, `doc_props.title/authors`. Each sampled sidecar's `partial_md5_checksum` equals the stats `book.md5`, so the join in 1.3 works.
- Things the real data showed that the spec did not anticipate:
  - **`summary.modified` is when the status was last changed, which is not always when the book was finished.** Two books were marked complete on the same day, and one of them has almost no reading in the stats (it was probably read outside KOReader). See D8.
  - **Images and documents also get `book` rows.** Wallpapers (1 page, 0 page views) and the KOReader quickstart HTML appear both in `book` and in `history.lua`. See D9.
  - Books can have `book` rows but no `page_stat_data` rows.
- SQLite versions: the device ships 3.53 (`base/thirdparty/sqlite/CMakeLists.txt`) and the tests use 3.45 (WSL Ubuntu). Both support window functions (3.25+). `ljsqlite3` returns integer columns as `int64_t` cdata (`init.lua:148,205`), so the on-device query adapter converts them with `tonumber`.

## 2. Decisions

| # | Decision | Why |
|---|---|---|
| D1 | Plugin modules live under a namespace folder, `wrapped.koplugin/wrapped/{core,ui,share}/`, and are loaded as `require("wrapped/core/stats")`. | KOReader appends every plugin folder to one global `package.path`, and `require` caches modules by name for the whole process (`frontend/pluginloader.lua:242,283-285`). A bare `core/stats` or `ui/footer` could collide with another plugin or with KOReader's own `frontend/ui/...`. The core vs KOReader split is unchanged: `wrapped/core/` is pure Lua; `wrapped/ui/` and `wrapped/share/` hold all KOReader glue. |
| D2 | `branding.lua` stays at the plugin root and is loaded with `dofile(plugin_path .. "/branding.lua")`. | CLAUDE.md names that exact file, and loading it by path avoids claiming the global module name `branding`. |
| D3 | `_meta.lua` has no `name` field. | `pluginloader.lua:259` warns that it is deprecated; the plugin's name comes from `main.lua`. |
| D4 | The test runner blocks `require` of KOReader modules (`ui/`, `ffi/`, `gettext`, ...). | This enforces "pure logic runs with plain luajit" mechanically instead of relying on discipline. |
| D5 | The Kindle scripts copy with `robocopy /E` and never use `/PURGE` or `/MIR`. | Never delete anything on the Kindle. A file removed from the repo has to be removed from the device by hand. |
| D6 | `pull-stats.ps1` prints the relevant lines of `settings.reader.lua` but does not copy the file. | That file can contain sync credentials (kosync user key), which we do not need. |
| D7 | Pages read = distinct rescaled pages from the `page_stat` view. Reading time = sum of `page_stat_data.duration`. | This matches KOReader's own numbers (owner checklist item 2 compares against them). |
| D8 | Finish date of a `complete` book = the **earlier** of `summary.modified` and the date of its last reading session. If only one of them exists, use that one. | Marking books complete in bulk pushes `modified` later than the real finish, while reopening a finished book pushes the last session later. The earlier of the two is right in both cases. |
| D9 | Top books and top authors only include books with at least 5 minutes of reading in the year (`MIN_BOOK_SECONDS`). The finished-books wall includes every `complete` book, even with 0 minutes. | This keeps wallpapers and glanced-at documents out of the rankings, while still crediting books that were read elsewhere and then marked complete. |
| D10 | Local tests run in WSL Ubuntu (`luajit` 2.1, `libsqlite3` 3.45) through `scripts/test.ps1`. | Linux is closer to the Kindle, and the SQL runs on real SQLite through a small FFI binding (`tests/helpers/sqlite.lua`), not a mock. |

## 3. Metric definitions
Filled in during M1 (see PROJECT.md section 6 for the spec).

## 4. Known limitations
- Reading times inherit KOReader's per-page clamp (5 s to 120 s by default), so they are approximate.
- "Finished in a year" depends on the book being marked complete in KOReader, and on its file still being in history (section 1.3).
- PDF/DjVu covers are grayscale on the phone and story cards (they are rendered pages on a grayscale device). EPUB-family covers are in full color.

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

What was built (`wrapped/ui/covers.lua`, with the pure parts in `wrapped/core/`):
1. **Find the file.** The stats only know the partial MD5, so the plugin looks at the paths KOReader already knows (`history.lua` sidecars, the cover-browser cache rows). Then it scans the library folders (depth 4, at most 4000 entries) and matches on `util.partialMD5`, which reads only 12 KB per file. It reproduces `book.md5` exactly (checked on 4 of the owner's books).
2. **Get the cover, best source first:** a custom cover set in KOReader (`DocSettings:findCustomCoverFile`); then the book file itself (our MOBI/AZW parser, `core/mobi.lua`, then CRE's `getCoverPageImageData()` for EPUB/FB2, then a rendered first page for PDF/CBZ/DjVu); then the cover-browser cache. Only a book with none of these gets the typographic cover, and the count is reported in **About**.
3. **Cache** under `koreader/wrapped/cache/`: the original image bytes (color, for the phone), a grayscale `<md5>.thumb.png` sized for the largest e-ink use, and `index.json`, which also records misses so a coverless book is not searched again. **Recompute** clears it.
4. **Never block the UI.** The screens open first, with typographic covers. Covers are then prepared one book per `UIManager:scheduleIn(0.05)` tick, and the screens that show covers redraw once when they are ready.

What the owner's real files showed (2026-12-09, local only):
- The cover-browser cache had covers for only 2 of the owner's books, at 78x117 px. Most `.mobi` rows say `cover_fetched = Y` but have no image. So **extraction from the book file is the main path** and the cache is the backup.
- The cache blob is zstd-compressed raw pixels: exactly `cover_bb_stride * cover_h` bytes, type 1 (8-bit gray) on this device (`tests/test_cover_cache.lua`).
- Calibre-made MOBIs often have no EXTH cover record, and their *first image record* is a logo, a map or a blank. The *first image shown in the text* is the cover. See D12.

### 1.5 Platform features the later milestones rely on
| Need | KOReader piece | Where |
|---|---|---|
| QR code | `QRWidget` (uses `ffi/qrencode`) | `frontend/ui/widget/qrwidget.lua`, `qrmessage.lua` |
| PNG export | `Blitbuffer:writePNG(filename)` | `base/ffi/blitbuffer.lua:2390-2440` |
| HTTP server | `ui/message/simpletcpserver` plugged into the UI loop with `UIManager:insertZMQ` (no polling timer needed) | `plugins/httpinspector.koplugin/main.lua:96-110` |
| Wi-Fi | `NetworkMgr:isWifiOn/isConnected/runWhenConnected` | `frontend/ui/network/manager.lua:182-713` |

LAN IP address: `require("ffi/netinfo")`, `NetInfo:new():retrieve()` lists the interfaces with `ipv4` and `wireless` flags. As a fallback, a UDP socket "connected" to a public address reveals the local address with `getsockname()` (no packet is sent). On Kindle the firewall drops incoming connections, so the server opens its port with `iptables` the way `httpinspector.koplugin` does, and closes it again on stop.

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
| D11 | Cover lookup is by partial MD5, with the file found from history first and a bounded library scan last. | The stats DB has no paths (1.3), books get moved, and `util.partialMD5` is cheap (12 KB per file). |
| D12 | MOBI covers: EXTH 201 (cover), then EXTH 202 (thumbnail), then the guide's `cover` reference, then the **first image in text order**, accepted only if it is cover-shaped (at least 4 KB, at least 300 px tall, height 1.1 to 2.2 times the width). | On the owner's Calibre books the first image *record* was a logo, a map or a blank square, but the first image *in the text* was the cover. The shape test rejects logos and maps rather than show a wrong picture. Verified by eye on 8 real books: 7 real covers, 1 with no cover at all. |
| D13 | Our own pure-Lua MOBI reader (`core/mobi.lua`, PalmDOC decompression) runs before KOReader's CRE engine. | It runs and is tested off-device on real books, it handles the text-order rule above, and it avoids opening a full document in the reader process just for a picture. HUFF/CDIC-compressed books fall through to CRE. |
| D14 | Covers are prepared asynchronously after the screens open. Screens show the typographic cover until then and redraw once. | PROJECT.md: covers must never block the UI. Decoding a 2 MP JPEG on the PW4 takes noticeable time. |
| D15 | The share server serves only GET/HEAD for a fixed list of paths. The page, `wrapped.json` and the covers all need a 96-bit random token, compared in constant time. The server stops when the Share screen closes or after 5 idle minutes. | Reading history is private, and the page is plain HTTP on a shared LAN. The router is pure Lua (`core/router.lua`) and unit-tested; the socket glue (`share/server.lua`) stays thin. |
| D16 | The phone page draws the story cards itself, on a `<canvas>`, from `wrapped.json` and the color covers. | The Kindle has a grayscale screen and little RAM; the phone has color and a fast CPU. Cards come out at exactly 1080x1920 in color, with no image encoding on the device. |
| D17 | In the synthetic sample year (preview tool, phone-page test data) every book gets the typographic cover. | The synthetic books have no files, and showing real covers for made-up reading data would be misleading. |
| D18 | The phone page restores canvas `letterSpacing` to `'0px'`, not to the value it read. | In Chromium a fresh context reports `""`, and assigning `""` is ignored, so tracked text leaked into every later line. Found by eye in the browser preview. |
| D19 | Book statuses come from every sidecar found in the library folders (the same bounded walk as the covers), not only from books in reading history. Copies of one book (same partial MD5) merge: complete if any copy says so, finished on the earliest date. A complete book with no statistics still joins the library wall, titled from its sidecar, then the MOBI header, then the file name. | The owner's first device test: two books marked complete in 2026 were missing because they had left `history.lua`, and KOReader had recorded no reading time for them. A book re-marked complete in a later year (bulk "mark as read") keeps its first finish date. |
| D20 | A cover from the weakest source (the first picture in a MOBI's text) is dropped when it looks like a scanned title page: under 1% colored samples and at least 30% near-white (`core/covercheck.lua`, decoded in color with TurboJPEG). The book gets the typographic cover. | One of the owner's books has only a black-and-white title page; as a "cover" it looked like a mistake. Measured on the owner's books: title page 0% colored, palest real cover 7%. |
| D21 | The viewer ignores taps for 0.4 s after a screen is drawn, and redraws for covers only if a placeholder was shown, with a partial (non-flashing) refresh. | On the device, taps made while a cover screen was drawing were replayed afterwards and skipped a page; covers that were already cached still caused a second full flash. |
| D22 | Top authors count every book with 5+ minutes of reading time plus every finished book, ranked by time, then by number of books. An author with no recorded time shows "1 book finished" instead of "0m". | The owner's first device test showed only 2 authors: most of their finished books were read before KOReader's statistics were on. |
| D24 | Saving from the phone page: where a share sheet with files exists, "Save all" uses it; on an iPhone it opens a sheet with every picture for press-and-hold > Save to Photos; elsewhere it downloads the nine PNGs. No zip, no Instagram button. | The page is plain http on a LAN, not a secure context, so phones hide the Web Share API and iPhones send downloads to Files. Press-and-hold is the only way into Photos there. A zip (tried first) landed in Files; "Open Instagram" could not attach a picture, so it was removed. |
| D26 | The cards come in two formats from one renderer: stories (1080 x 1920) and posts (1080 x 1350). Layouts size their blocks from the content area, and short cards drop optional rows (most-read row, runner-up line). | The owner wants carousel posts as well as stories. |
| D25 | The story cards are posters with their own design language (moods, pixel stars, hard shadows), replacing the minimal mockup style. | The owner's feedback: the cards must look good enough to be shared. |
| D27 | The e-ink screens follow the card posters in grayscale (`ui/poster.lua`): the card moods mapped to gray by luminance, the same motifs, card units (screen width / 360). Covers are not tilted. | The owner liked the cards' personality and wanted the Kindle to match. The Blitbuffer only rotates in 90 degree steps, so tilts would need a slow per-pixel rotation. |
| D28 | The device has no demo mode: the menu offers only the years in the reader's own statistics. The synthetic year stays for tests, the preview tool and README pictures, on a computer. | The owner's call: people who install it should only ever see their own Wrapped, never made-up numbers. |
| D29 | No "Save to Kindle" export: the Share screen has only "Done". | The recap can be reopened from Tools > Reading Wrapped at any time, so saved copies of the screens added nothing; the owner preferred a simpler last screen. |
| D23 | The phone page and story cards use the owner's brand palette (charcoal, gray, Hot Pink; Card Pink covers), kept in one place at the top of `web/cards.js` and `web/style.css`. The e-ink screens stay grayscale (see D30 for colour screens). | Cards posted to Instagram should look like the rest of the owner's feed. |
| D30 | On colour e-ink the screens use the cards' colours. `core/palette.lua` (pure, unit-tested) holds a gray and a colour palette as 0xRRGGBB; the viewer turns colour on per paint when `Screen:isColorEnabled()` and the framebuffer is RGB. Gray values always draw as `Color8`, so black-and-white screens draw byte-for-byte as before. Coloured fills use `paintRectRGB32` and coloured text an RGB32 glyph blend, because KOReader's `paintRect` and `RenderText` reduce every colour to gray. On colour hardware the cover cache also keeps `<md5>.color.png`; covers cached earlier get one from their cached original in the background. | People with a Colorsoft or a colour Kobo saw the gray frames. Following KOReader's own Color rendering switch means no new setting. Small coloured text is kept out because the colour filter layer of Kaleido screens blurs it. |

## 3. Metric definitions (implemented in M1)
The pure modules are in `wrapped.koplugin/wrapped/core/`. Each line names its test.

**Data flow:** `db.collect(query, year)` runs 6 SQL queries and returns small tables. `stats.build(raw, {statuses, now, branding})` turns them into the Wrapped result. The `query(sql, ...)` function is injected: lua-ljsqlite3 on the Kindle, an FFI binding in tests.

| Metric | Definition | Where |
|---|---|---|
| Year window | `[local midnight Jan 1, local midnight Jan 1 next year)` as unix seconds (`dates.year_bounds`), compared with `start_time` so the index is used | `test_db` "time zone" |
| Reading time | sum of `page_stat_data.duration` in the window. Approximate because of KOReader's 5..120 s clamp | `test_db`, `test_synthetic` |
| Pages read | distinct pages from the `page_stat` view (rescaled to the current page count) | `test_db` "rescaled" |
| Local date / hour | SQLite `date(...)` / `strftime('%H', ...)` with `'localtime'`; a page view counts toward the hour it started in | `test_db` |
| Day read | a local date with at least 60 s of reading | `test_stats` "read_days" |
| Longest streak | longest run of consecutive read days inside the year; ties go to the earliest; clipped at Jan 1 and Dec 31 | `test_stats` "streak", "year boundary" |
| Session | a run of page views of one book where each view starts at most 300 s after the previous one ended (`LAG` + running `SUM` in SQL). Session length = sum of durations | `test_db` "sessions" |
| Monthly / weekday | sums of daily seconds by month / weekday (1 = Sunday) | `test_stats` |
| Biggest day, peak hour | maximum; ties go to the earliest | `test_stats` |
| Top books | in-year time >= 5 min (D9), by time, then title. "Days to finish" = first to last in-year reading date, inclusive | `test_stats` "top_books" |
| Top authors | split on newline, trim, collapse spaces, merge case-insensitively, prefer the mixed-case spelling. Each co-author gets the book's full time; an author listed twice in one book counts once | `test_stats` "top_authors" |
| Finished in year | sidecar `status == "complete"` and finish date (D8) in the year. Books read outside KOReader still count | `test_stats` "finished_books" |
| Heatmap levels | read days split into quartiles of time: levels 1..4, 4 = darkest; days not read = 0 (lightest). This follows the mockup's 5 grays | `test_layout` "heat levels" |
| Days in window | days so far for the current year, the full year for past years (used by Clockwork) | `test_stats` |

**Archetypes** (`archetype.lua`): the table in PROJECT.md section 7, with all numbers in `archetype.C`. Ties follow `archetype.PRIORITY` (the table order). The runner-up appears only when its strength is strictly above 0.6. Under 5 h or under 10 read days the result is "Just Getting Started". Binge uses the top `ceil(10%)` of read days. Snack is 0 with fewer than 50 sessions. (`test_archetype`: every archetype wins on a crafted input, plus tie-break, runner-up and not-enough-data cases.)

**Layout** (`layout.lua`, device px, `unit` = screen width / 536):
- The cover wall follows SCREENS.md section 8 exactly, plus a gap of 2 above 200 books. It is tested for N = 1, 2, 7, 11, 24, 25, 60, 61, 100, 150, 200, 201 and 500 at mockup and device scale: every cell inside, no overlaps, 2:3 cells. It reproduces the mockups' 4x3 grid for 11 books and 13x8 for 100.
- The heatmap grid has 53 columns, or 54 in a leap year that starts on a Saturday (2028). Cell and gap are computed from the width; on the device that gives exactly the mockup's 14 + 3 px.

**Synthetic year** (`synthetic.lua`): 26 public-domain books, deterministic seed, night-heavy hours, seasonal reading rates, a planted Mar 2–24 streak (other runs capped at 20 days), sessions stopped at midnight, one book abandoned, one co-authored. The default seed gives about 174 h, 22 finished books and Night Owl. `luajit scripts/make-demo-data.lua [year]` writes `tmp/demo-statistics.sqlite3` and prints the summary.

**Checked on the owner's real copy** (local only, nothing committed): the pipeline runs on the real schema. The totals match a direct SQL sum, 2 books are found finished (one of them only through its sidecar), and the wallpapers and quickstart guide stay out of the top lists.

## 4. Off-device tools
Nothing in the KOReader UI can run on a PC without a KOReader build, so three small tools cover the gap:
- **`tools/preview.lua`** renders the 9 e-ink screens to PNG at 1072x1448, with the real screen modules. It borrows KOReader's own `ffi/blitbuffer.lua` (pure-Lua fallback path), FreeType binding and `rendertext.lua` from a source checkout, and stubs the rest (device, cache, logger). Modes: `demo`, `real` (the owner's private copy), `sparse`, `empty`. It caught several real layout bugs before any device test. Differences from the device: the C blitbuffer is not used, and real covers come only from the cover-browser cache (no JPEG decoder).
  `luajit tools/preview.lua <koreader-source> tmp/preview-demo demo`
  Add `color` as a fourth argument to render the colour e-ink version into an RGB buffer.
- **`tools/make_json.lua`** writes `tmp/web/wrapped.json` (demo or real) plus real covers in `tmp/web/covers/`, the same data the Kindle serves.
- **`tools/dev_server.py`** serves the phone page and that data on `127.0.0.1:8765` with the same routes (tokens are ignored). The page was checked in a phone-sized browser viewport with real, demo, one-book, empty and very-long-title data. `stack()` in `cards.js` logs a console warning whenever a card's content would overflow.

## 5. Known limitations
- Reading times inherit KOReader's per-page clamp (5 s to 120 s by default), so they are approximate.
- "Finished in a year" depends on the book being marked complete in KOReader, and on its file still being in history (section 1.3).
- PDF/DjVu covers are grayscale on the phone and story cards (they are rendered pages on a grayscale device). EPUB-family covers are in full color.
- Some books have no real cover image at all, or only a title page (D20). They get the typographic cover (a printed-style design, not a placeholder box), and **About** reports how many.
- Reading time only exists for books read in KOReader with statistics on. A book read elsewhere, or before statistics were on, still counts as finished (D19) but cannot appear in the top books or hours.
- The phone page is plain HTTP on the LAN, which is not a "secure context", so the Web Share API with files is often unavailable. The share button only appears when `navigator.canShare({files})` says yes; press-and-hold and download always work.
- Guest Wi-Fi networks that isolate devices block the phone from reaching the Kindle.

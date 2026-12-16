# Kindle Wrapped: full project description

## 1. Vision
Every December, Spotify Wrapped goes viral. Readers have nothing like it. **Kindle Wrapped** turns a reader's year of reading into a swipeable recap that runs *on the Kindle itself*, and then lets them save shareable Instagram-story cards to their phone in one scan. Every card carries the author's handle, so it doubles as publicity for the project.

Success looks like: a polished GitHub repo (README with GIF, install steps), a short demo video of the e-ink screens, and a story post that people want to copy.

## 2. Target and constraints
- Kindle Paperwhite 4 (10th gen), firmware 5.18.1.1.1, jailbroken with AdBreak, KOReader v2026.07.2 (installed via KindleForge), KUAL present.
- Screen 1072x1448 @ 300 ppi, 16 grays, slow refresh; about 512 MB RAM; touch only (no page-turn buttons).
- Language on device: **Lua / LuaJIT via KOReader's plugin API** (the most efficient option: no extra runtime, KOReader already provides widgets, fonts, touch, e-ink refresh, SQLite, sockets, QR and PNG writing). No Python on device.
- Phone page: plain HTML/CSS/JS, no build step, no CDN.
- Offline-first. Fits comfortably in a few MB.

## 3. Architecture
```
 KOReader (on the Kindle)
 +-----------------------------------------------------------+
 |  wrapped.koplugin                                         |
 |                                                           |
 |  db.lua ---> stats.lua ---> archetype.lua   (pure logic)  |
 |   (SQLite      (metrics)     (personality)                |
 |    + sidecars)       |                                    |
 |                      v                                    |
 |             wrapped.json (cached result)                  |
 |                 |                    |                    |
 |                 v                    v                    |
 |      ui/ screens 1-9           share/ HTTP server         |
 |      (e-ink widgets)           + QR + web/ (static)       |
 +-----------------------------------------------------------+
                                        |  same Wi-Fi
                                        v
                           Phone browser: web/index.html
                           renders 9 story cards with canvas,
                           saves PNGs, shows credits/links
```
Why this split: heavy, pretty rendering (color story cards with good fonts) is cheap in a phone browser and expensive on a Kindle, so the Kindle computes numbers and draws only e-ink screens; the phone draws the social cards from `wrapped.json`.

## 4. Repo layout
```
kindle-wrapped/
  CLAUDE.md  PROJECT.md  SCREENS.md  README.md  LICENSE(later)  .gitignore
  design/                      frames (PNG) + source markup (reference only)
  wrapped.koplugin/            <- what gets copied to koreader/plugins/
    _meta.lua  main.lua  branding.lua
    wrapped/   (namespace folder: modules load as require("wrapped/core/stats"); see docs/how-it-works.md D1)
      core/  db.lua  stats.lua  archetype.lua  layout.lua  format.lua  (pure logic)
      ui/    base_screen.lua  intro.lua  hours.lua  top_book.lua  streak.lua
             rhythm.lua  top5.lua  authors.lua  library.lua  share.lua
             widgets/ footer.lua  dither.lua  cover.lua  bars.lua  heatmap.lua
      share/ server.lua  qr.lua
    web/   index.html  app.js  style.css  fonts/
    assets/ fonts/ (Literata, Inter static TTFs + OFL licenses)
  tests/   run.lua  test_stats.lua  test_layout.lua  test_archetype.lua
  fixtures/ synthetic.lua (generator)   private/ (gitignored: real data)
  scripts/ deploy.ps1  pull-stats.ps1  pull-log.ps1  make-demo-data.lua
  docs/    install.md  how-it-works.md  media/ (screenshots, GIF)
```
(Adjust names as needed, but keep the pure-logic / KOReader-glue split.)

## 5. Data sources (verify every schema against the real files before coding)
1. **`koreader/settings/statistics.sqlite3`** (written by KOReader's Statistics plugin). From memory it has a `book` table (`id, title, authors, notes, last_open, highlights, pages, series, language, md5, total_read_time, total_read_pages`) and `page_stat_data` (`id_book, page, start_time, duration, total_pages`; start_time = unix epoch seconds, duration = seconds). **Confirm with `.schema` on the real file** (the owner's copy: `fixtures/private/`), because versions differ. Open read-only on device via `lua-ljsqlite3` (see how `plugins/statistics.koplugin` does it).
2. **Sidecar files** `<book>.sdr/metadata.<ext>.lua`: reading status (`summary.status`: complete / reading / abandoned), `percent_finished`, `summary.modified`, rating, highlights. Read via KOReader's `DocSettings`. This is how to decide "finished in <year>".
3. **Covers (real covers are required, placeholders are only a last-resort fallback)**: KOReader's cover cache `koreader/settings/bookinfo_cache.sqlite3` (CoverBrowser plugin's BookInfoManager) or extracting from the book. Study `plugins/coverbrowser.koplugin/bookinfomanager.lua` for how cover blobs are stored (compression, size, type) and reuse its API if possible instead of re-implementing it. Fall back to the typographic placeholder cover ONLY if a book has no cover image at all, and count and report those cases. Never block the UI on cover extraction: show placeholders first, fill covers lazily, and cache scaled grayscale thumbnails under `koreader/wrapped/cache/`.
4. Where the owner keeps books: `Books/` with a `Read/` subfolder of finished books. Do NOT rely on it (other users won't have it); it may optionally hint "finished".
5. Reference source: clone `https://github.com/koreader/koreader` at tag `v2026.07.2` into `../_refs/koreader` (outside this repo, never committed) and read it as the authoritative API reference: `plugins/statistics.koplugin`, `plugins/coverbrowser.koplugin`, `plugins/httpinspector.koplugin`, `frontend/ui/widget/qrmessage.lua`, `frontend/ui/network/manager.lua`, `frontend/docsettings.lua`, `frontend/ffi/blitbuffer.lua`.

## 6. Metric definitions (write these as tested functions; document them in docs/how-it-works.md)
Year window = Jan 1 to Dec 31 of the chosen year, in the device's local time zone (use `os.date("*t", ts)` on `start_time`).
- **Reading time** = sum of `page_stat_data.duration` in the window. KOReader already clamps very short and very long page views, so totals are approximate; say so in the docs.
- **Sessions**: group consecutive page views of one book with gaps under 5 minutes (configurable). Needed for median session length and "longest session".
- **Day read** = a local date with at least 60 seconds of total reading.
- **Longest streak** = longest run of consecutive days read; return start and end dates.
- **Monthly hours** array of 12; **hourly seconds** array of 24 (by local hour of `start_time`, splitting nothing: attribute a page view to its start hour).
- **Books finished in year** = books whose sidecar status is complete AND whose completion date (`summary.modified`, fallback last_open) is in the window.
- **Per-book**: time in year, pages read, days to finish (first to last session date), cover key.
- **Top books / top authors** by time in the year (authors aggregated across books; split multi-author strings on newline, trim, case-fold for merging, keep the nicest display form).
- **Biggest day**, **days read**, **late share** (share of time between 22:00 and 02:00), and the other archetype inputs below.
- Do aggregation in SQL where possible (GROUP BY month / hour / date / book) and finish small results in Lua.

Cached result `koreader/wrapped/wrapped-<year>.json` (and the same shape served to the phone):
`{year, generated_at, totals{seconds,pages,books_finished,days_read}, monthly_seconds[12], hourly_seconds[24], heatmap[{date,seconds}], streak{days,start,end}, biggest_day{date,seconds}, top_books[{title,author,seconds,pages,days}], top_authors[{name,seconds,books}], library[{title,author,cover_key}], archetype{name,strength,runner_up,runner_up_strength,detail}, branding{instagram,github,display_name}}`.
Recompute only when `statistics.sqlite3` mtime is newer than the cache.

## 7. Archetype engine (`core/archetype.lua`, pure, fully unit tested)
Each archetype has a strength 0..1; the highest wins; the runner-up is shown if its strength is above 0.6. Ties break by a fixed priority list. Require a minimum amount of data (for example at least 5 hours and 10 days) or return a friendly "Not enough reading yet" archetype.

| Name | Strength |
|---|---|
| Night Owl | share of time 22:00 to 02:00 divided by 0.5 |
| Early Bird | share of time 04:00 to 08:00 divided by 0.4 |
| Lunch Break Reader | share of time 11:00 to 14:00 divided by 0.4 |
| Marathon Reader | median session minutes divided by 60 |
| Snack Reader | 15 divided by median session minutes (needs at least 50 sessions) |
| Clockwork Reader | days read divided by days in window, divided by 0.8 |
| Weekend Warrior | Saturday and Sunday share of time divided by 0.6 |
| Binge Reader | share of total time in the top 10 percent of reading days, divided by 0.5 |
All strengths clamp to 1. Each archetype also returns one human sentence (for example "62% of your reading happened between 10 PM and 2 AM. Your peak hour was 11 PM."). Constants live in one table so they are easy to tune. Version 2 ideas, NOT in v1: Speed Demon / Slow Burner (pages per hour depends on font size, so it needs calibration), Genre Hopper (needs genre metadata).

## 8. On-device UI (KOReader widgets)
- Entry: the plugin adds "Reading Wrapped" to KOReader's main menu (Tools, or its own top-level entry); it asks which year when more than one year has data (default: current year, or last year if it is January).
- Each screen is a `Widget` subclass drawing into KOReader's blitbuffer with `paintTo`, wrapped in a full-screen container with tap/swipe handling (`GestureRange`). Shared base class handles the label row, footer, and navigation.
- Study KOReader's own full-screen widgets (for example `ui/widget/` examples such as the reader's overlays and `QRMessage`) to follow its conventions for sizing (`Screen:scaleBySize`, `Screen:getWidth()`), fonts (`Font:getFace`), and refresh (`UIManager:setDirty(widget, "full")` on screen change, `"ui"` or `"fast"` for partial updates).
- Build `widgets/dither.lua` once (tile-based dither fill) and reuse it for bars, spines and cover placeholders; this is the visual signature.
- Layout math (adaptive cover wall, bar scaling, heatmap geometry) lives in `core/layout.lua` as pure functions returning rectangles, so it is unit tested and the widgets just paint them. The cover wall algorithm is in SCREENS.md section 8.
- Fonts: ship static TTFs in `assets/fonts/`, register them, and fall back to KOReader's bundled fonts if a file is missing.
- Performance: compute stats on a coroutine or in chunks with `UIManager:scheduleIn` while showing "Counting your pages..." so the UI never freezes; each screen builds its widget lazily when first shown.

## 9. Share flow
1. Share screen opens: ensure Wi-Fi is on (`NetworkMgr`, ask the user to connect if not), get the LAN IP (see `httpinspector.koplugin` / `NetworkMgr` for how), pick a port (default 8080, fall back to a random free one), generate a random token.
2. Start a tiny HTTP server (LuaSocket, non-blocking, polled by `UIManager:scheduleIn` roughly every 100 ms while the share screen is open; call `UIManager:preventStandby()` so the Kindle stays awake). Study `httpinspector.koplugin` and reuse its approach. Routes (GET only, whitelist, no directory listing): `/?k=<token>` serves `web/index.html`; `/app.js`, `/style.css`, `/fonts/*` static; `/wrapped.json?k=<token>` the cached result; `/cover/<cover_key>.jpg?k=<token>` the real cover images (needed for the story cards). Everything else is 404. Reading history is private, so every data route requires the token; the server stops when the screen closes or after 5 minutes.
3. Show the QR encoding `http://<ip>:<port>/?k=<token>` (use KOReader's QR support; check `qrmessage.lua`).
4. Phone page (`web/`): fetch `wrapped.json`, draw nine 1080x1920 cards on `<canvas>` using the bundled fonts and the design in SCREENS.md, show them as thumbnails and large `<img>` (so long-press save works), provide "Save all 9 cards" (sequential `<a download>` links) and a "Share to Instagram" button that uses the Web Share API with files when available. NOTE: the page is plain `http://` on a LAN, which is NOT a secure context, so `navigator.share` with files may be unavailable; always keep the download / long-press path working and feature-detect the share button. Footer shows the branding (Instagram, GitHub, display name) and a "Get it for your Kindle" link. All text and links come from `branding.lua` via `wrapped.json`.
5. "Save to Kindle" exports grayscale PNGs of the nine e-ink screens to `koreader/wrapped/exports/<year>/` (milestone 5; check `Blitbuffer:writePNG` or equivalent in the KOReader source).

## 10. Demo / privacy mode
`fixtures/synthetic.lua` builds a believable synthetic year (a few dozen fictional or public-domain books, realistic sessions) in the same SQLite schema. Used for tests and screenshots (the device itself has no demo mode, D28), so the public repo and the videos never show the owner's real reading data unless they choose to.

## 11. Testing
Unit (laptop, `luajit tests/run.lua`): every metric against hand-computed fixtures; streak edge cases (year boundaries, single day, no data); timezone handling; the archetype engine (each archetype wins on a crafted fixture; tie-breaks; not-enough-data); the cover wall algorithm for N = 1, 2, 7, 11, 24, 25, 60, 61, 100, 150, 200 (every cell inside the area, no overlap, 2:3 ratio, never scrolls).
Time-box a desktop KOReader emulator on this machine (WSL2 or a Linux build) to iterate on UI without the device; if it is not working within 30 minutes, skip it and iterate on the Kindle.
**On-device checklist** (run and report each item; the owner confirms):
1. Plugin appears in the menu after restarting KOReader; no errors in `crash.log`.
2. Real stats load in under a few seconds; the numbers look plausible versus KOReader's own statistics screen.
3. All 9 screens render with the right fonts, no clipped text, dither looks good at 300 ppi; navigation by tap and swipe works; Back exits cleanly.
4. The cover wall shows every finished book on one screen.
5. Share screen: QR scans from the owner's phone on the same Wi-Fi; the phone page loads; cards render; Save works; the server stops when leaving the screen.
6. No lasting changes to KOReader settings or the owner's data; the device stays responsive (check memory and battery behavior); uninstall = delete the plugin folder.
7. Colour e-ink (needs a colour device; the owner's PW4 is gray): the 9 screens use the brand colours, covers are in colour, small text stays sharp, and turning KOReader's Color rendering off brings back the gray screens. On the gray PW4, check the screens look exactly as before.

## 12. Milestones and gates
- **M0 Recon**: create the repo skeleton, clone the KOReader reference, inspect the real DB schema (ask the owner to run `pull-stats.ps1`), write down findings in `docs/how-it-works.md`.
- **M1 Core**: `db`, `stats`, `archetype`, `layout` + synthetic fixtures + tests, all green.
- **M2 First light on the Kindle**: plugin menu entry, intro + hours screens, deploy script, owner tests on the device. **GATE: owner confirms it runs.**
- **M3 All screens**: screens 3 to 8 with real covers and the adaptive wall.
- **M4 Share**: server, QR, phone page, story cards, branding.
- **M5 Polish**: demo mode, exports, performance pass, edge cases (new reader with little data, huge libraries, other years), README with GIF, `docs/install.md`.
- **M6 Release prep**: LICENSE (propose MIT, confirm with the owner), third-party notices (fonts are OFL), secret/data scan, version tag, release zip containing only `wrapped.koplugin/`.
After M2 and again after M4 the owner tests on the device before you go on.

## 13. GitHub (only after the owner says the Kindle tests pass)
1. `git init` happens at the start (default branch `main`) and you commit locally with clear messages as you go.
2. At the gate: run `gh auth status`. If not logged in, STOP and tell the owner to run `gh auth login` in this terminal themselves (browser login). Never ask for a password or token in chat.
3. Run a data scan first: `git ls-files` and a search for `*.sqlite3`, `*.sdr`, `My Clippings`, `.env`, `*.core`, tokens. Nothing personal may be tracked or exist in history.
4. Create the repo PRIVATE under the owner's account: `gh repo create Noodle-dev08/kindle-wrapped --private --source=. --remote=origin --push` (confirm the name with the owner first).
5. Report the repo URL. Making it public is a separate step the owner must request; before that, walk the public checklist (LICENSE, README, no private data in history, demo media).

## 14. Risks and open questions (surface early, do not hide)
- Cover extraction and the cover cache format may be awkward; the placeholder fallback keeps the feature shippable.
- Drawing dithered fills and many small covers on a blitbuffer must stay fast; profile on the device.
- HTTP over LAN is not a secure context (see section 9); the LAN may block device-to-device traffic (guest networks).
- Statistics durations are approximate; some readers have little or no data.
- The owner's display name for the footer is not decided yet: ask once at the start, keep it a config value.
- Fonts: confirm static TTFs load in KOReader's FreeType; otherwise use bundled fonts.

## 15. Out of scope for v1
Python or compiled code on the device, cloud sync, accounts, analytics, Speed Demon / Slow Burner / Genre Hopper archetypes, support for non-KOReader (stock Kindle) reading data.

# A beginner's tour of Kindle Wrapped

This page explains the project from zero: what each folder is for, how a number goes from your Kindle to an Instagram card, and the ideas behind it. No programming background is assumed beyond "I know what a file and a function are".

## 1. The one-sentence version

KOReader (the reading app on the Kindle) already writes down every page you turn and how long you stayed on it. This project **reads that log, turns it into a year of statistics, and draws it as pictures**: nine screens on the Kindle, and ten color cards on your phone.

That is a classic data pipeline, the same shape as most data-science work:

```
  raw data            clean + aggregate          features / results           presentation
page-turn log  ──▶   SQL: totals per day,   ──▶  streak, top book,      ──▶  e-ink screens
(SQLite file)        per hour, per book          archetype, top authors      + phone cards
```

## 2. The words you need

| Word | What it means here |
|---|---|
| **KOReader** | A free, open-source reading app. On a jailbroken Kindle it replaces Amazon's reader. |
| **Plugin** | An add-on that KOReader loads at start-up. Ours is the folder `wrapped.koplugin/`. KOReader finds it because the name ends in `.koplugin`. |
| **Lua** | The programming language KOReader is written in. Small, fast, a bit like Python with `end` instead of indentation. **LuaJIT** is the fast version KOReader runs. |
| **SQLite** | A database that lives in one file. KOReader keeps your reading log in `statistics.sqlite3`. You ask it questions in **SQL**. |
| **Module** | One `.lua` file that gives back a table of functions, like a Python module. You load it with `require("wrapped/core/stats")`. |
| **Unit test** | A small program that calls a function with known input and checks the answer, e.g. "these reading days should give a 3-day streak". |
| **e-ink** | The Kindle's paper-like screen: grayscale, and slow to refresh. That's why the screens are drawn in gray and redraw only when you swipe. |
| **LAN** | Your home Wi-Fi network. The phone page only works for devices on the same Wi-Fi as the Kindle. |
| **Git / GitHub** | Git records every version of the files on your PC (each save point is a **commit**). GitHub is a website that keeps a copy (**push** = upload your commits). |

## 3. The folder map

```
kindle-wrapped/
├── wrapped.koplugin/        ← THE PRODUCT: this folder is what goes on the Kindle
│   ├── _meta.lua            name and description KOReader shows in its plugin list
│   ├── main.lua             the entry point: adds "Reading Wrapped" to the Tools menu
│   ├── branding.lua         your Instagram / GitHub handles, in one place
│   ├── assets/fonts/        Literata + Inter fonts, bundled so nothing is downloaded
│   ├── wrapped/
│   │   ├── core/            the BRAIN: pure logic (maths, SQL, formats), no screen code
│   │   ├── ui/              the FACE: everything that draws on the Kindle
│   │   └── share/           the server that sends your Wrapped to your phone
│   └── web/                 the phone page (HTML/CSS/JavaScript) that draws the color cards
├── tests/                   unit tests for everything in core/
├── tools/                   developer helpers that run on your PC, never on the Kindle
├── scripts/                 PowerShell scripts: test, deploy to the Kindle, pull logs
├── docs/                    install guide, design decisions, this tour, README pictures
├── design/                  the original mock-ups (pictures + markup) the screens are based on
├── README.md                the front page of the GitHub repo
├── PROJECT.md, SCREENS.md   the full plan and the spec of every screen
├── CLAUDE.md                instructions for the AI assistant that helped build it
└── PROGRESS.md              a diary of what was built and found, milestone by milestone
```

The single most important design idea is the split between **`core/`** and **`ui/`**:

- **`core/`** files never touch KOReader. They take plain data in and give plain data out. That means they run on your PC with plain `luajit` and can be tested quickly and automatically.
- **`ui/`** and **`share/`** files talk to KOReader (screen, touch, Wi-Fi). Those can only really be checked on the Kindle.

So the risky maths is tested on the PC, and the Kindle-only part is kept as thin as possible. Interviewers like hearing this: it's called *separating pure logic from side effects*.

## 4. Follow one number: "your longest streak"

Here is the full journey of one statistic, file by file.

1. **You read.** KOReader saves one row per page view in `statistics.sqlite3`: which book, when you started, and how many seconds you stayed on the page.
2. **You tap Tools → Reading Wrapped.** `main.lua` runs. It picks the year (this year, or last year during January) and asks `ui/data.lua` for the results.
3. **`ui/data.lua`** opens the database **read-only**, so the plugin can never damage your stats. If it already computed this year earlier, it loads the saved result (the cache) instead of recomputing.
4. **`core/db.lua`** sends SQL like "total seconds read per day this year". SQLite does the heavy work and returns about 365 small rows instead of thousands of page views. This is the "aggregate in the database, not in a loop" rule from `CLAUDE.md`. It matters on a device with little memory.
5. **`core/stats.lua`** turns those rows into results. `stats.longest_streak` walks through the reading days and counts the longest run of consecutive days. `core/dates.lua` does the calendar maths (leap years, month lengths) on plain day numbers. Plain day numbers avoid daylight-saving bugs.
6. **`tests/test_stats.lua`** checks this with hand-made examples where the right answer was worked out on paper first.
7. **`ui/screens/streak.lua`** draws the number big on the screen, plus a calendar of the year. It uses helpers from `ui/poster.lua` (the shared look), `ui/draw.lua` (text and shapes) and `core/shapes.lua` (the geometry of the stars, rays and calendar grid).
8. **`ui/viewer.lua`** shows the screens one at a time and handles swipes and taps.
9. **On the last screen**, `share/server.lua` starts a tiny web server and shows a QR code. Your phone opens `web/index.html`. `web/app.js` downloads the results as JSON, and `web/cards.js` draws the same streak as a full-color card you can save.

Every other number (hours, top book, authors…) goes along the same path.

## 5. The files in `core/` (the brain)

| File | What it does |
|---|---|
| `db.lua` | All the SQL: reading per day, per hour, per book, the book catalog, and **sessions**. A session is a run of page views with less than 5 minutes between them, found with SQL window functions (`LAG`, `SUM … OVER`). |
| `stats.lua` | Turns query results into the Wrapped: total time, monthly hours, streak, peak hour, top 5 books, top authors, finished books. |
| `archetype.lua` | Your "reading personality" (Night Owl, Snack Reader, Binge Reader…). Each type gets a score from 0 to 1 from simple rules, and the highest score wins. It's a small, explainable rule-based classifier, and all the thresholds live in one table, `C`. |
| `dates.lua` | Calendar maths: day numbers, weekdays, month lengths. |
| `format.lua` | Turns numbers into text: "18h 42m", "1,204 pages", dates. |
| `textwrap.lua` | Breaks long titles into lines, and adds "…" when they don't fit. |
| `layout.lua` | Computes rectangles (where each cover goes in the library wall), so the geometry can be tested. |
| `shapes.lua` | Geometry of the decorations: the pixel star, sunburst rays, halftone dots, calendar grid. |
| `mobi.lua` | Reads Kindle book files (MOBI/AZW3) byte by byte to find the real cover picture inside. |
| `covercheck.lua` | Decides whether a picture is a real cover or just a title page. |
| `router.lua` | The rules of the share server: which web addresses are allowed and the secret one-time key. No networking code, so it is fully tested. |
| `json.lua` | Writes the results as JSON, the text format the phone page reads. |
| `synthetic.lua`, `schema.lua` | Generate a believable *fake* year of reading for tests and README pictures, so your real data never has to leave your PC. |
| `dither.lua` | The dot texture used on gray areas of the e-ink screens. |

## 6. The files in `ui/` and `share/` (the face)

| File | What it does |
|---|---|
| `main.lua` (in the plugin root) | Adds the menu item, picks the year, lists "Other years". |
| `ui/data.lua` | Opens the database read-only, reads which books you marked finished, and caches results in `koreader/wrapped/`. |
| `ui/library.lua` | Finds the book files on the Kindle, to read statuses and covers. |
| `ui/covers.lua` | Gets each book's **real** cover: from KOReader's cover cache, or by opening the book file. |
| `ui/viewer.lua` | The full-screen slideshow: swipe, tap, page dots, partial refreshes so the screen doesn't flash. |
| `ui/poster.lua` | The shared "poster" style: the four moods (bright, dark, blush, paper) turned into grays, plus big numbers, stars, rays and tickets. |
| `ui/screens/*.lua` | One file per screen: intro, hours, top_book, streak, rhythm, top5, authors, library, share. |
| `ui/widgets/chrome.lua` | The frame every screen shares: the label at the top and the dots and hint at the bottom. |
| `ui/widgets/cover.lua` | Draws one book cover, or the typographic placeholder if a book truly has none. |
| `ui/draw.lua`, `ui/fonts.lua` | Low-level painting: text, rectangles, and loading the bundled fonts. |
| `share/server.lua` | The Wi-Fi server. It only runs while the Share screen is open, needs the secret key from the QR code, and switches itself off after 5 idle minutes. |

## 7. The phone page (`web/`)

Plain HTML, CSS and JavaScript, with no frameworks and no internet needed:

- `index.html`: the page skeleton.
- `style.css`: how the page looks.
- `app.js`: downloads your results from the Kindle, shows the card grid, and handles "Save".
- `cards.js`: draws each of the 10 cards pixel by pixel on an HTML `<canvas>`, in two sizes: **story** (1080×1920) and **post** (1080×1350).

The Kindle screens in `ui/screens/` are the same designs as these cards, turned into gray.

## 8. Testing and tools (on your PC)

- `tests/run.lua` runs all **106** tests. `test_syntax.lua` even checks every Lua file for typos before anything goes on the Kindle.
- `tools/preview.lua` draws the 9 Kindle screens as PNG pictures on your PC, using KOReader's own drawing code. That's how the README pictures were made.
- `tools/make_json.lua` + `tools/dev_server.py` let you open the phone page in a desktop browser.
- `scripts/deploy.ps1` copies the plugin to the Kindle. It never deletes anything there.

Run the tests yourself (from the project folder, in PowerShell):

```powershell
wsl -d Ubuntu -- luajit tests/run.lua
```

## 9. Privacy, in one paragraph

Your real reading data is never in git. The `.gitignore` file lists what git must skip: the stats database, backups, book sidecar folders and `tmp/`. Tests and pictures use the synthetic year. Before the first push, the git history was also scanned and cleaned so no book titles from your own library remain in old versions of files.

## 10. How to talk about it (data science + AI angle)

- **Data engineering:** read an undocumented SQLite schema from a real app, and push aggregation into SQL (window functions for session detection) because the device is memory-limited.
- **Feature engineering:** raw page views become features: hours per month, peak hour, session lengths, weekday share, streaks.
- **Rule-based classification:** the reader archetype is an explainable scoring model with tunable thresholds. A natural next step would be clustering real readers' features (k-means) to discover archetypes from data instead of hand-written rules.
- **Data visualization:** the same results are drawn for two very different screens: grayscale e-ink and full-color social cards.
- **Software practice:** pure logic separated from device code, 106 unit tests, synthetic test data to protect privacy, and a deploy script with safety rules.
- **AI-assisted development:** built with Claude Code as a pair programmer. You set the requirements, made the design decisions and tested on the real device.

## 11. Where to start reading

1. `wrapped.koplugin/main.lua`: short, and everything starts here.
2. `wrapped.koplugin/wrapped/core/stats.lua`: the actual statistics.
3. `tests/test_stats.lua`: the same statistics, with examples you can follow by hand.
4. `wrapped.koplugin/wrapped/core/archetype.lua`: the personality rules.
5. `wrapped.koplugin/web/cards.js`: how a card is drawn.

Each file starts with a comment that explains *why* it exists. Read that comment first.

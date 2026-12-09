# Kindle Wrapped: project memory for Claude Code

A "Spotify Wrapped" for e-readers. It runs ON the Kindle as a KOReader plugin, reads KOReader's own reading statistics, and shows a swipeable 9-screen yearly recap on the e-ink display. It can also serve a small web page over Wi-Fi so a phone can save Instagram-story cards.

Owner: Instagram @nadareadss, GitHub Noodle-dev08. This is a portfolio project, so code quality, a clean README and a good demo matter.

Read `PROJECT.md` (full design), `SCREENS.md` (screen specs) and `design/` (PNG frames + source markup) before writing code.

## Target (hard constraints)
- Device: Kindle Paperwhite 4 (10th gen), firmware 5.18.1.1.1, jailbroken, KOReader v2026.07.2. Screen 1072x1448 @ 300 ppi, grayscale e-ink, about 512 MB RAM, slow refresh.
- On-device code is **Lua (LuaJIT) using the KOReader plugin API**. No Python, no Node and no compiled binaries on the device.
- The phone page is plain HTML/CSS/JS with no build step and no external requests (fonts and libraries are bundled, so it works offline on a LAN).
- Everything works offline. The only network use is the optional LAN share server.
- Be frugal: do SQL aggregation in SQLite, not Lua loops over raw rows; cache the computed result; avoid full-screen e-ink flashes except on screen changes.

## Covers (hard rule)
- Every cover shown in the product (top book, top 5, library wall, phone page, story cards) must be the book's REAL cover, taken from the book itself or KOReader's cover cache. The drawn covers in `design/` are mockup placeholders only.
- A typographic placeholder is allowed ONLY for a book that truly has no cover image; never use it when a real cover can be extracted. Report to the owner how many books fell back.

## Repo rules
- Work only inside this repo folder. Never write to the Kindle drive except through `scripts/deploy.ps1`, and only after the user confirms. Never delete anything on the Kindle.
- Pure logic (stats, archetypes, layout math) lives in modules that do NOT `require` any KOReader module, so they run with plain `luajit` and unit tests. KOReader-specific code (widgets, db handle, gestures, network) lives only under `wrapped.koplugin/wrapped/ui/` and `wrapped.koplugin/wrapped/share/`. Pure modules are in `wrapped.koplugin/wrapped/core/`. All modules are namespaced (`require("wrapped/core/stats")`) because KOReader shares one global `package.path` across plugins (docs/how-it-works.md, D1).
- Personal data never enters git. `fixtures/private/`, `backups/`, `*.sqlite3`, `*.sdr/`, `My Clippings.txt` and exports are gitignored. Public tests, the preview tool and README pictures use the synthetic fixture generator (there is no demo mode on the device).
- Branding lives in one file (`wrapped.koplugin/branding.lua`): instagram `nadareadss`, github `Noodle-dev08`, `display_name` (ask the owner; leave empty until given).
- Never ask the user for passwords or tokens in chat. GitHub login is done by the user running `gh auth login` themselves.

## Workflow gates
1. Build and unit-test locally.
2. Deploy to the Kindle (with the owner's OK) and run the on-device checklist in `PROJECT.md` section 11.
3. Only after the owner says the Kindle tests pass: create a PRIVATE GitHub repo and push. Making it public is a separate, explicit later step.

## Commands (create these early and keep them working)
- `luajit tests/run.lua` runs the unit tests. On this Windows PC LuaJIT lives in WSL Ubuntu: `powershell scripts/test.ps1` (or `wsl -d Ubuntu -- luajit tests/run.lua`).
- `powershell scripts/deploy.ps1 -KindleDrive E:` copies the plugin to the Kindle.
- `powershell scripts/pull-stats.ps1 -KindleDrive E:` copies `statistics.sqlite3` into `fixtures/private/`.
- `powershell scripts/pull-log.ps1 -KindleDrive E:` copies `koreader/crash.log` for debugging.

## Style
- Small modules, short functions, comments for the "why". English identifiers.
- Every metric has a unit test with a hand-computed expected value.
- Keep UI sizes proportional to `Screen:getWidth()` and `Screen:getHeight()`, never hard-coded pixels, so it survives other Kindle models.

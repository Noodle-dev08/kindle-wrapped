# Progress log (overnight autonomous session, 2026-12-09)

Resumable checklist. Update after every step. Everything on-device is **untested on device**.

## Rules for tonight (from the owner)
- No E:/Kindle access, no deploy/pull scripts, no git push / gh. Local commits only.
- Plugin must never crash KOReader: pcall around entry points, friendly errors.
- Real covers only; typographic fallback only for books with truly no cover.
- Sparse real data must degrade gracefully; demo data shows the full design.
- Finish with MORNING.md.

## Done
- M0, M1 (committed): core modules + 68 tests (`powershell scripts/test.ps1`).
- Fonts downloaded (Literata 3.103, Inter 4.1), 8 TTFs + OFL in `wrapped.koplugin/assets/fonts/`.
- M2 code started: ui/fonts.lua, ui/draw.lua, ui/data.lua, ui/widgets/chrome.lua, ui/screens/intro.lua, hours.lua.

## Next (in order)
1. viewer.lua + main.lua (menu, year picker, demo mode, pcall wrappers).
2. Covers: core/mobi.lua (EXTH 201 cover), bookinfo cache decode, tests on fixtures/private/Books.
3. Cover thumbnail cache + typographic fallback.
4. Screens 3-9.
5. Preview renderer (dev tool) to eyeball screens off-device.
6. Share server, QR, export PNGs; phone page + story cards.
7. Docs, MORNING.md.

## Findings / decisions (details in docs/how-it-works.md)
- Cover cache (bookinfo_cache.sqlite3): only 2 of the owner's books have a cached cover, and those are 78x117 px thumbnails (too small for screen 3). Most .mobi rows have cover_fetched=Y but no cover. So extracting from the book file is the main path.

## Blockers / needs the owner
- (none yet)

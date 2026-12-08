# Progress log (overnight autonomous session, 2026-12-09)

Resumable checklist. Update after every step. Everything on-device is **untested on device**.

## Rules for tonight (from the owner)
- No E:/Kindle access, no deploy/pull scripts, no git push / gh. Local commits only.
- Plugin must never crash KOReader: pcall around entry points, friendly errors.
- Real covers only; typographic fallback only for books with truly no cover.
- Sparse real data must degrade gracefully; demo data shows the full design.
- Finish with MORNING.md.

## Done
- M0, M1 (committed): core modules + tests (`powershell scripts/test.ps1`).
- Fonts (Literata 3.103, Inter 4.1), 8 TTFs + OFL in `wrapped.koplugin/assets/fonts/`.
- M2 (commit 5b76e5f): ui/fonts, ui/draw, ui/data, chrome (header/footer), intro + hours screens, viewer (tap/swipe/keys), main.lua menu (year picker, other years, demo, recompute, about).
- Covers:
  - core/mobi.lua: EXTH 201/202 → guide cover → first image in the text (PalmDOC-decompressed), accepted only if cover-shaped. Tested with synthetic MOBIs + private books (7 of 8 have a cover; one has none).
  - ui/covers.lua: md5 → file lookup (history sidecars, cover-browser paths, library scan, util.partialMD5), custom cover → file → KOReader cache → fallback; caches originals (color) + gray thumbs; get(md5, w, h) crop-to-fill; original() for the phone.
  - core/layout.lua: cover_fit, contain (tested).
  - test_cover_cache.lua: zstd blob = stride*h 8-bit pixels (private, 6 covers).

## Next (in order)
1. Screens 3-9 (top_book, streak, rhythm, top5, authors, library, share) + typographic fallback cover widget.
2. Preview renderer (dev tool) to eyeball screens off-device (time-boxed).
3. Share server, QR, export PNGs; phone page + story cards.
4. Docs, MORNING.md.

## Findings / decisions (details in docs/how-it-works.md)
- Cover cache (bookinfo_cache.sqlite3): only 2 of the owner's books have a cached cover, 78x117 px. Most .mobi rows have cover_fetched=Y but no cover. So extracting from the book file is the main path.
- Calibre MOBIs without cover metadata: the first image *record* is often a logo, map or blank; the first image *shown in the text* is the cover (verified by eye on several private books).
- Pride and Prejudice (B&N edition) has no cover image, only a title-page image, which we use (it passes the cover-shape test). Question for owner in MORNING.md.
- The owner's 2026 Wrapped needs 3 covers: predicted 3 real, 0 fallback.
- util.partialMD5 on the files matches statistics.sqlite3 book.md5 (checked for 4 books).
- Demo mode: synthetic books have no files, so their covers are the typographic design (documented).

## Blockers / needs the owner
- (none yet)

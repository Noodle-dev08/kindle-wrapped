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
  - core/mobi.lua: EXTH 201/202 → guide cover → first image in the text (PalmDOC-decompressed), accepted only if cover-shaped. Tested with synthetic MOBIs + the owner's private books (7 of 8 have a cover; 1 has none).
  - ui/covers.lua: md5 → file lookup (history sidecars, cover-browser paths, library scan, util.partialMD5), custom cover → file → KOReader cache → fallback; caches originals (color) + gray thumbs; get(md5, w, h) crop-to-fill; original() for the phone.
  - core/layout.lua: cover_fit, contain (tested).
  - test_cover_cache.lua: zstd blob = stride*h 8-bit pixels (private, 6 covers).

- M3/M4 code (commit f33fe76): screens 3-9, cover widget with typographic fallback, async covers, share router (tested), LAN server, QR screen, PNG export.
- Preview tool (commit 1a5fef9): tools/preview.lua renders all 9 screens off-device; fixed what it found.
- Phone page (commit 4f56c7d): web/index.html, style.css, cards.js, app.js; tools/make_json.lua, tools/dev_server.py. Checked in a phone viewport with real, demo, one-book, empty and long-title data; fixed letterSpacing leak, top-book and top-5/authors overflow, ellipsis, long cover words.
- Docs: README (portfolio), docs/install.md, docs/how-it-works.md (covers, share, tools, D11-D18).

## Next (in order)
1. Overnight scope complete; MORNING.md written (uncommitted: it names the owner's books).
2. Waiting for the owner: deploy + on-device checklist, then the answers to the questions in MORNING.md.

## Findings / decisions (details in docs/how-it-works.md)
- Cover cache (bookinfo_cache.sqlite3): only 2 of the owner's books have a cached cover, 78x117 px. Most .mobi rows have cover_fetched=Y but no cover. So extracting from the book file is the main path.
- Calibre MOBIs without cover metadata: the first image *record* is often a logo, map or blank; the first image *shown in the text* is the cover (verified by eye on 4 of the owner's books).
- One of the owner's books has no cover image, only a title-page image, which we use (it passes the cover-shape test). Question for owner in MORNING.md.
- The owner's 2026 Wrapped needs 3 covers: predicted 3 real, 0 fallback.
- util.partialMD5 on the files matches statistics.sqlite3 book.md5 (checked for 4 books).
- Demo mode: synthetic books have no files, so their covers are the typographic design (documented).

## Blockers / needs the owner
- On-device testing (deploy + PROJECT.md section 11 checklist).
- The book whose only picture is a title page: keep that image as its cover, or use the typographic cover? (title in MORNING.md, which is not committed)
- display_name for the footer (still empty).

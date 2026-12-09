# Kindle Wrapped

**A "Spotify Wrapped" for your e-reader.** A KOReader plugin that turns your own reading statistics into a 9-screen recap of your year, drawn for e-ink and shown right on the Kindle. From the last screen your phone can scan a QR code and save ten Instagram cards in full color.

Everything runs on the device. No account and no cloud: your reading data never leaves the Kindle, except to a phone on your own Wi-Fi when you choose to share.

### On your phone: ten cards to share

| Intro | Your year | Top book | Rhythm | Top 5 | Library |
|---|---|---|---|---|---|
| ![Intro card](docs/media/card-intro.png) | ![Your year card](docs/media/card-summary.png) | ![Top book card](docs/media/card-top-book.png) | ![Rhythm card](docs/media/card-rhythm.png) | ![Top 5 card](docs/media/card-top-5.png) | ![Library card](docs/media/card-library.png) |

### On the Kindle: the same designs, in grayscale for e-ink

| Intro | Top book | Reading rhythm | Every book finished |
|---|---|---|---|
| ![Intro screen](docs/media/eink-01-intro.png) | ![Top book screen](docs/media/eink-03-top_book.png) | ![Rhythm screen](docs/media/eink-05-rhythm.png) | ![Library screen](docs/media/eink-08-library.png) |

<sub>A synthetic sample year: the Kindle screens come from the off-device preview tool at the Paperwhite's 1072x1448, the cards from the phone page itself. Sample books have no files, so they show the typographic cover design. With your own books, the plugin uses each book's real cover.</sub>

> **Status:** v0.1. Tested on a Kindle Paperwhite 4 with KOReader v2026.07.2: the nine screens, real covers, and sharing to a phone over Wi-Fi. The core logic has 106 unit tests.

## What you get

1. **Your year**: total hours read, in one big number.
2. **Hours**: reading time by month, with your biggest month.
3. **Top book**: the book you spent the most time with, shown with its real cover.
4. **Streak**: your longest run of reading days, plus a full-year heatmap.
5. **Rhythm**: your reader archetype (Night Owl, Snack Reader, Binge Reader...) and when in the day you read.
6. **Top 5**: your five most-read books.
7. **Authors**: your top author, and the runners-up.
8. **Library**: a wall of every book you finished. It fits on one screen whether you finished 1 book or 500.
9. **Share**: a QR code that opens a page on your phone with ten story or post cards to save and share.

## Install

Short version: copy `wrapped.koplugin/` into `koreader/plugins/` on your e-reader and restart KOReader. You need KOReader with its **Reading statistics** plugin turned on (it is on by default). The full guide, with a Windows deploy script, is [docs/install.md](docs/install.md).

Then open **Tools → Reading Wrapped**. It shows your own reading only: there is no sample data on the device.

## How it works

```
statistics.sqlite3 ──SQL aggregation──▶ core/stats ──▶ cached result (JSON)
 book sidecars (.sdr) ─status─┘              │
 book files / cover cache ──▶ ui/covers ─────┼──▶ 9 e-ink screens (KOReader widgets)
                                             └──▶ LAN server ──▶ phone page ──▶ 10 story cards
```

- **Pure Lua core** (`wrapped/core/`): SQL aggregation, metrics, archetypes, layout math, a MOBI cover reader and the HTTP router. It never touches KOReader, so it runs and is tested with plain `luajit`.
- **KOReader glue** (`wrapped/ui/`, `wrapped/share/`): the widgets, the cover cache and the network server.
- **Real covers**: each cover comes from KOReader's cover cache, or is extracted from the book file itself. For MOBI, the plugin parses EXTH metadata, the guide, then the first picture in the text. Grayscale thumbnails go to the e-ink screens; the original color images go to the phone.
- **Private sharing**: the server answers only on your LAN, only with a random one-time token, serves a fixed list of files, and shuts itself down when you leave the share screen or after 5 idle minutes.

The full design notes, KOReader source references and every decision with its reason are in [docs/how-it-works.md](docs/how-it-works.md).

New to the code? [docs/tour.md](docs/tour.md) is a beginner-friendly tour: what every folder does, and how one statistic travels from the Kindle to a story card.

## Develop

The tests and tools need [LuaJIT](https://luajit.org) (on Windows, inside WSL Ubuntu) and `libsqlite3`.

| Task | Command |
|---|---|
| Unit tests | `luajit tests/run.lua` (Windows: `powershell scripts/test.ps1`) |
| Render the 9 e-ink screens to PNG | `luajit tools/preview.lua <koreader-source> tmp/preview demo` |
| Build test data for the phone page | `luajit tools/make_json.lua demo` |
| Serve the phone page locally | `python tools/dev_server.py 8765`, then open http://localhost:8765/ |
| Sample statistics database | `luajit scripts/make-demo-data.lua` |
| Deploy to a Kindle (Windows) | `powershell scripts/deploy.ps1 -KindleDrive E:` |

The preview tool needs a checkout of the [KOReader source](https://github.com/koreader/koreader) (tag `v2026.07.2`), since it borrows KOReader's blitbuffer and FreeType bindings.

Your personal reading data stays out of git: `fixtures/private/`, `*.sqlite3`, `*.sdr/` and exports are ignored. Tests and the demo use a synthetic year instead.

## Credits

Made by **[@nadareadss](https://instagram.com/nadareadss)**, GitHub [Noodle-dev08](https://github.com/Noodle-dev08).

- Built on [KOReader](https://github.com/koreader/koreader) and its reading-statistics plugin.
- Fonts: [Literata](https://github.com/googlefonts/literata) and [Inter](https://github.com/rsms/inter), both under the SIL Open Font License (bundled in `wrapped.koplugin/assets/fonts/`).

License: [AGPL-3.0](LICENSE), the same license as KOReader. The bundled fonts keep their own SIL Open Font License.

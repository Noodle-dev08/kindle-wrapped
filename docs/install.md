# Installing Kindle Wrapped

Kindle Wrapped is a KOReader plugin: one folder, `wrapped.koplugin`, that goes in KOReader's `plugins` folder. Nothing else on the device changes.

> **Status:** tested on a Kindle Paperwhite 4 with KOReader v2026.07.2. Back up your `koreader/settings` folder before installing anyway (Option B, step 2 shows how).

## Get the plugin
- **Easiest:** [download `kindle-wrapped.zip`](https://github.com/Noodle-dev08/kindle-wrapped/releases/latest/download/kindle-wrapped.zip) (the download starts by itself) and unzip it. You get one folder, `wrapped.koplugin`. Then follow **Option B** below.
- **With the source:** click the green **Code** button → **Download ZIP** (or `git clone`). You need this for Option A, which uses the deploy script in `scripts/`.

## What you need
- An e-reader running **KOReader** (developed against v2026.07.2 on a jailbroken Kindle Paperwhite 4). Other KOReader devices should work, because every size is computed from the screen size, but they are untested.
- KOReader's **Reading statistics** plugin turned on (it is on by default). Kindle Wrapped reads its database, `koreader/settings/statistics.sqlite3`.
- Optional, for the phone story cards: the e-reader and the phone on the same Wi-Fi network. A guest network that isolates devices will not work.

## Option A: Windows with the deploy script

First open PowerShell **in the repo folder** (for example `cd D:\kindle-wrapped`). From any other folder, Windows answers "the term 'scripts/deploy.ps1' is not recognized". Plug the Kindle in over USB. These examples assume the Kindle shows up as drive `E:`; check its letter in File Explorer.

1. **Preview what would be copied.** This writes nothing:
   ```powershell
   powershell scripts/deploy.ps1 -KindleDrive E: -DryRun
   ```
2. **Deploy.** The first time, the script backs up `koreader/settings` and `settings.reader.lua` into `backups/` on your PC, then asks you to type `yes`:
   ```powershell
   powershell scripts/deploy.ps1 -KindleDrive E:
   ```
   It copies the plugin into `E:\koreader\plugins\wrapped.koplugin`. It never deletes anything on the Kindle.
3. **Eject the Kindle safely**, then restart KOReader (top menu → ☰ → Exit → Restart KOReader).

## Option B: by hand (any computer)

1. Connect the e-reader over USB.
2. Back up the `koreader/settings` folder somewhere on your computer.
3. Copy the `wrapped.koplugin` folder (the whole folder, not just its contents) into `koreader/plugins/`.
4. Eject the device and restart KOReader.

## Using it
- Open a book or the file browser, then **Tools → Reading Wrapped**.
- **Show my 2026 Wrapped** opens the recap for the current year (in January, last year's). Your other years are listed under **Other years**.
- Tap anywhere in the right two thirds of the screen, or swipe left, for the next screen. Tap the left third, or swipe right, to go back. Tap the top-left corner (or press Back) to close the recap.
- **Recompute (clear cache)** recounts everything. The result is cached, so the recap opens fast the second time.

### Sharing to your phone
1. Go to the last screen, **Share**. If Wi-Fi is off, KOReader asks to turn it on.
2. Scan the QR code with your phone's camera. The page opens in the phone's browser and draws ten cards.
3. Choose **Stories** (9:16) or **Posts** (4:5). **Save all** on an iPhone shows every picture in one list: press and hold each one, then tap **Save to Photos**. On Android and computers it downloads all the pictures (the browser may ask once to allow several downloads). An iPhone cannot save to Photos in one tap from this page: that needs a secure (https) page, and the Kindle serves plain http on your Wi-Fi.
4. Leaving the Share screen stops the server. It also stops by itself after 5 idle minutes, and the link stops working.

Your Wrapped stays in **Tools → Reading Wrapped**: open it again whenever you like.

## Where it keeps its files
| Path | What |
|---|---|
| `koreader/plugins/wrapped.koplugin/` | the plugin |
| `koreader/wrapped/cache/` | the computed result and cover thumbnails (safe to delete) |

Kindle Wrapped only reads your statistics and book files. It never changes them.

## Uninstall
Delete `koreader/plugins/wrapped.koplugin/`, and if you like `koreader/wrapped/` too. Restart KOReader.

## Troubleshooting
- **The menu entry is missing:** make sure the folder is named exactly `wrapped.koplugin` and sits directly in `koreader/plugins/`, then restart KOReader.
- **"Reading statistics are off":** turn on the Reading statistics plugin (Tools → More tools → Plugin management) and read for a while.
- **Something went wrong:** the plugin shows a short message instead of crashing. Details are in `koreader/crash.log`. On Windows, `powershell scripts/pull-log.ps1 -KindleDrive E:` copies it to your PC.
- **The phone page does not load:** check that both devices are on the same network and that it is not a guest network. Then open the Share screen again for a fresh link.

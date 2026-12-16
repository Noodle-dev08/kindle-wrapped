# Kindle Wrapped

**Like Spotify Wrapped, but for your books.** Kindle Wrapped looks at what you read this year on your Kindle and turns it into a fun recap: how many hours you read, your favourite book, your longest reading streak, your "reading personality", and a wall of every book you finished.

You can look at it right on your Kindle. You can also scan a code with your phone and save pretty pictures to post on Instagram.

It's free, it needs no account, and your reading never goes on the internet.

### What it looks like on your phone

| Intro | Your year | Top book | Rhythm | Top 5 | Library |
|---|---|---|---|---|---|
| ![Intro card](docs/media/card-intro.png) | ![Your year card](docs/media/card-summary.png) | ![Top book card](docs/media/card-top-book.png) | ![Rhythm card](docs/media/card-rhythm.png) | ![Top 5 card](docs/media/card-top-5.png) | ![Library card](docs/media/card-library.png) |

### What it looks like on your Kindle

| Intro | Top book | Reading rhythm | Every book finished |
|---|---|---|---|
| ![Intro screen](docs/media/eink-01-intro.png) | ![Top book screen](docs/media/eink-03-top_book.png) | ![Rhythm screen](docs/media/eink-05-rhythm.png) | ![Library screen](docs/media/eink-08-library.png) |

<sub>These pictures use a pretend reader's year. Yours will show your own books, with their real covers.</sub>

---

## ⚠️ Before you start: will this work on my Kindle?

Please check all three. If one is a "no", Kindle Wrapped won't work for you yet.

1. **Your Kindle is jailbroken.** A normal Kindle from the shop can't run this. "Jailbroken" means the Kindle was unlocked so it can run extra apps. If you've never heard of this, your Kindle is probably not jailbroken, and Kindle Wrapped isn't for you yet.
2. **Your Kindle has the KOReader app.** KOReader is a free reading app for jailbroken Kindles. Kindle Wrapped is an add-on for it. ([How to install KOReader](https://github.com/koreader/koreader/wiki/Installation-on-Kindle-devices))
3. **You read your books in KOReader.** Kindle Wrapped only knows about reading you did **inside KOReader**. Books you read in Amazon's normal Kindle reader aren't counted.

You will also need:

- **A computer** (Windows or Mac) to download the file.
- **The USB cable** for your Kindle.

---

## How to install it (step by step)

### Step 1: Download Kindle Wrapped

### 👉 [Click here to download Kindle Wrapped](https://github.com/Noodle-dev08/kindle-wrapped/releases/latest/download/kindle-wrapped.zip)

The download starts by itself. The file is called **`kindle-wrapped.zip`** and it goes to your **Downloads** folder.

### Step 2: Unzip it

A zip file is like a box with things packed inside. You need to open the box.

- **On Windows:** open your Downloads folder. Right-click `kindle-wrapped.zip` and choose **Extract All…**, then click **Extract**.
- **On a Mac:** open your Downloads folder and double-click `kindle-wrapped.zip`.

Inside, you'll find a folder called **`wrapped.koplugin`**. That folder is Kindle Wrapped. (On Windows it may be inside another folder called `kindle-wrapped`. Open that one to find it.)

### Step 3: Plug in your Kindle

1. Connect your Kindle to the computer with the USB cable.
2. Open your Kindle like a USB stick:
   - **On Windows:** open **File Explorer** (the yellow folder icon). Click **Kindle** on the left side.
   - **On a Mac:** open **Finder**. Click **Kindle** on the left side.

### Step 4: Copy the folder onto your Kindle

1. On your Kindle, open the folder **`koreader`**.
2. Inside it, open the folder **`plugins`**.
3. Drag the **`wrapped.koplugin`** folder from Step 2 into this `plugins` folder.

When you're done, it should look like this on your Kindle:

```
Kindle
└── koreader
    └── plugins
        └── wrapped.koplugin      ← the folder you just copied
```

**Important:** copy the whole `wrapped.koplugin` folder, not just the files inside it. And don't rename it.

### Step 5: Unplug and restart

1. Eject the Kindle before unplugging it:
   - **On Windows:** right-click **Kindle** in File Explorer and choose **Eject**.
   - **On a Mac:** click the little eject arrow ⏏ next to **Kindle** in Finder.
2. Unplug the cable.
3. On your Kindle, open KOReader. Tap the top of the screen to open the menu, go to the last tab, and choose **Exit → Restart KOReader**.

That's it! Kindle Wrapped is installed. 🎉

---

## How to use it

### See your Wrapped on the Kindle

1. In KOReader, tap the top of the screen to open the menu.
2. Go to the **Tools** tab (the little wrench 🔧).
3. Tap **Reading Wrapped**, then **Show my 2026 Wrapped**.
4. Tap the right side of the screen to go to the next page. Tap the left side to go back.

Want to see an older year? Look under **Other years** in the same menu.

### Save the pictures on your phone

1. Make sure your Kindle and your phone are on the **same Wi-Fi**.
2. In your Wrapped, go to the very last page, **Share**. If your Kindle's Wi-Fi is off, it will ask to turn it on.
3. Open your phone's **camera** and point it at the square code (QR code) on the Kindle. Tap the link that pops up.
4. A page opens on your phone with 10 pictures. Choose **Stories** (for Instagram stories) or **Posts** (for your feed).
5. Tap **Save all**.
   - **On iPhone:** press and hold each picture, then tap **Save to Photos**.
   - **On Android:** the pictures download to your phone. It may ask you once to allow several downloads. Say yes.
6. When you're done, tap **Done** on the Kindle.

Your Wrapped stays in **Tools → Reading Wrapped**, so you can open it again any time.

---

## Questions

**Will it change my books or my reading data?**
No. It only reads them. It never changes or deletes anything.

**Does it send my reading to the internet?**
No. Everything stays on your Kindle. The only time anything leaves it is when you scan the code, and then it only goes to your own phone over your own Wi-Fi.

**What happens next year?**
It updates by itself. In January it still shows last year, so you have time to share it. From February it shows the new year. Your old years stay under **Other years**.

**It says "Reading statistics are off".**
In KOReader, go to **Tools → More tools → Plugin management** and turn on **Reading statistics**. Then read for a while and try again.

**I can't find Reading Wrapped in the menu.**
Check that the folder is called exactly `wrapped.koplugin` and is directly inside `koreader/plugins`. Then restart KOReader again.

**The page doesn't open on my phone.**
Make sure both are on the same Wi-Fi (not a "guest" Wi-Fi). Then go back to the Share page on the Kindle to get a fresh code.

**How do I remove it?**
Plug in your Kindle and delete the `wrapped.koplugin` folder from `koreader/plugins`. You can also delete the `koreader/wrapped` folder, where it keeps its saved results. Then restart KOReader.

**Does it work on other e-readers?**
It was made and tested on a Kindle Paperwhite (10th generation). It may work on other e-readers that run KOReader, such as Kobo, but that hasn't been tested.

**I have a colour e-reader. Will it be in colour?**
Yes. On a colour screen (like a Kindle Colorsoft or a Kobo with a colour screen) the screens and the book covers come out in colour, in the same pinks as the story cards. If you prefer black and white, turn off **Color rendering** in KOReader's screen settings. The colour version has only been checked on a computer so far, not on a real colour e-reader.

More help: [the full install guide](docs/install.md).

---

## Made by

Made by **[@nadareadss](https://instagram.com/nadareadss)** on Instagram. If you post your Wrapped, tag me, I'd love to see it!

- Built on [KOReader](https://github.com/koreader/koreader) and its reading statistics.
- Fonts: [Literata](https://github.com/googlefonts/literata) and [Inter](https://github.com/rsms/inter) (SIL Open Font License).
- License: [AGPL-3.0](LICENSE), the same as KOReader. You're free to use it and share it.

---

## For developers

<details>
<summary>How it works, and how to build and test it</summary>

```
statistics.sqlite3 ──SQL aggregation──▶ core/stats ──▶ cached result (JSON)
 book sidecars (.sdr) ─status─┘              │
 book files / cover cache ──▶ ui/covers ─────┼──▶ 9 e-ink screens (KOReader widgets)
                                             └──▶ LAN server ──▶ phone page ──▶ 10 story cards
```

- **Pure Lua core** (`wrapped/core/`): SQL aggregation, metrics, archetypes, layout math, a MOBI cover reader and the HTTP router. It never touches KOReader, so it runs and is tested with plain `luajit`.
- **KOReader glue** (`wrapped/ui/`, `wrapped/share/`): the widgets, the cover cache and the network server.
- **Real covers**: each cover comes from KOReader's cover cache, or is extracted from the book file itself. Grayscale thumbnails go to the e-ink screens; the original color images go to the phone.
- **Private sharing**: the server answers only on your LAN, only with a random one-time token, serves a fixed list of files, and shuts itself down when you leave the share screen or after 5 idle minutes.

Design notes and every decision with its reason: [docs/how-it-works.md](docs/how-it-works.md). A beginner-friendly tour of the code: [docs/tour.md](docs/tour.md).

The tests and tools need [LuaJIT](https://luajit.org) (on Windows, inside WSL Ubuntu) and `libsqlite3`.

| Task | Command |
|---|---|
| Unit tests (112) | `luajit tests/run.lua` (Windows: `powershell scripts/test.ps1`) |
| Render the 9 e-ink screens to PNG | `luajit tools/preview.lua <koreader-source> tmp/preview demo` |
| Same, as a colour e-ink screen | `luajit tools/preview.lua <koreader-source> tmp/preview-color demo color` |
| Build test data for the phone page | `luajit tools/make_json.lua demo` |
| Serve the phone page locally | `python tools/dev_server.py 8765`, then open http://localhost:8765/ |
| Sample statistics database | `luajit scripts/make-demo-data.lua` |
| Deploy to a Kindle (Windows) | `powershell scripts/deploy.ps1 -KindleDrive E:` |

The preview tool needs a checkout of the [KOReader source](https://github.com/koreader/koreader) (tag `v2026.07.2`). Personal reading data stays out of git (`fixtures/private/`, `*.sqlite3`, `*.sdr/` are ignored); tests and pictures use a synthetic year.

</details>

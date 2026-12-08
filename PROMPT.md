# Prompt to paste into Claude Code

Paste everything between the lines into Claude Code, started inside `D:\kindle-wrapped`.

---

You are building **Kindle Wrapped**, a "Spotify Wrapped" for e-readers that runs ON my Kindle as a KOReader plugin (Lua), plus a small phone web page that saves Instagram-story cards. I'm a CS student and this is a portfolio project, so I also want to understand what you build: explain decisions briefly as you go.

**First, read these files completely, in this order:** `CLAUDE.md`, `PROJECT.md`, `SCREENS.md`, `design/README.md`, then look at every image in `design/frames/` and skim `design/source/`. They are the spec. The PNG frames are the visual target (the numbers in them are sample data).

**Facts about me and my setup:** Windows PC. Kindle Paperwhite 4 (10th gen), firmware 5.18.1.1.1, jailbroken, KOReader v2026.07.2. The Kindle shows up as drive `E:` when plugged in by USB. Instagram `@nadareadss`, GitHub `Noodle-dev08`. Keep this folder as the project; do all work inside it (never inside the Kindle drive).

**How to work:**
1. Start with Milestone M0 from `PROJECT.md`: set up the repo skeleton and `git init` (branch `main`), clone the KOReader source at tag `v2026.07.2` into `../_refs/koreader` as your API reference, and tell me exactly which file(s) to copy from the Kindle (I will run `scripts/pull-stats.ps1` or copy them myself) so you can inspect the real database schema. Do not guess schemas or KOReader APIs: read them.
2. Ask me **once, up front**, for anything you need (my display name for the footer is not decided; if I don't answer, leave `display_name` empty and move on). Otherwise make sensible decisions yourself and record them in `docs/how-it-works.md`.
3. Then continue through the milestones in order. Use plan mode or a short written plan at the start of each milestone, keep tests green, and commit locally after each meaningful step.
4. **Stop and wait for me** at these gates: (a) before the first copy to the Kindle drive, (b) after M2, so I can test on the device with the on-device checklist, and (c) after M4. When you stop, give me a short numbered list of exactly what to do and what to report back.
5. **Never touch the Kindle drive** except through `scripts/deploy.ps1` after I say yes, never delete anything on it, and back up `koreader/settings` into `backups/` (gitignored) before the first deploy.
6. **Privacy:** my real reading data (`*.sqlite3`, `.sdr`, clippings, exports) must never be committed. Use the synthetic fixtures and a Demo mode for tests, screenshots and anything public.
7. **GitHub, only after I tell you the Kindle tests pass:** run `gh auth status`. If I'm not logged in, stop and tell me to run `gh auth login` myself; never ask me for a password or token. Then run the data scan from `PROJECT.md` section 13, and create a **private** repo `Noodle-dev08/kindle-wrapped` with `gh repo create ... --private --source=. --remote=origin --push` (confirm the name with me first). Tell me the URL. Do not make it public unless I ask.
8. Be honest about what you could not verify. If something can't be done the way the spec says (for example covers, the QR widget, or PNG export), say so, pick the best fallback, and keep going.

Begin now with M0. Summarize your plan in 10 lines or fewer, then start.

---

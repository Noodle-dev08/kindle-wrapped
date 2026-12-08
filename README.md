# Kindle Wrapped

This folder (`D:\kindle-wrapped`) is the dedicated home of the project. Claude Code works here and saves everything here.

What's in it:
- `PROMPT.md`: the prompt to paste into Claude Code.
- `CLAUDE.md`, `PROJECT.md`, `SCREENS.md`: the project brief Claude Code reads (design, architecture, data, screens, milestones).
- `design/`: PNG frames of every screen and the source markup of the prototype.
- `.gitignore`: already excludes your private reading data.

How to start:
1. Open a terminal in this folder (for example `cd D:\kindle-wrapped`) and run `claude`.
2. Open `PROMPT.md`, copy the text between the lines, and paste it.

Keep this folder off the Kindle drive. The Kindle only ever receives the finished plugin, through `scripts/deploy.ps1`.

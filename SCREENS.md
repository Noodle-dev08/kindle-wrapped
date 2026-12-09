# Screen specs

Reference images: `design/frames/*.png`. Exact markup: `design/source/*.dc.html`.
Mockup px x 2 = device px (mockup is 536x724, device is 1072x1448). Always derive sizes from the screen size.
All numbers in the mockups are SAMPLE DATA.

## Covers: real covers only
The covers in the reference frames are placeholders drawn for the mockup. In the product, every cover (screens 3, 6, 8, the phone page and the story cards) is the book's actual cover image, converted to grayscale for the e-ink screens and kept in color for the phone and story cards. The typographic pattern covers are only the fallback for a book that has no cover image at all.

## Visual language (e-ink)
- Colors: ink = black, paper = white (the mockup uses warm gray paper only to imitate e-ink). Grays: #333, #555, #888, #B5B2A8, #DAD7CD. Keep text at gray #555 or darker for readability.
- Fills: solid black, outline (2 px mockup, 4 px device), and **dithered** fills (ordered dot pattern, about 40 to 50 percent coverage; period 4 px mockup, 8 px device). Dither is the signature texture (bars, cover variants, spine illustration). Pre-build one tile and reuse it.
- Type: Literata for display and body (weights 400, 800, 900, italic for emphasis); Inter 500/700 for small labels. Use **static** TTF instances (variable fonts may not work in KOReader). If a font fails, fall back to KOReader's bundled Noto Serif and Noto Sans.
- Layout: 40 px mockup padding (80 px device); label row at top, content, footer at bottom. Footers share one component.
- Refresh: full refresh when entering or leaving a screen; no animation.

## Footer component (screens 1 to 8)
Left: 9 page dots (filled = current, outlined = others, 11 px mockup). Center: `@nadareadss`, 11 px Inter 500, letter-spacing 0.06em, gray #555. Right: hint text ("Tap to continue →", screen 1 "Tap to begin →", screen 9 "Home").
Top row: section label in 13 px Inter 700 uppercase with 0.22em tracking, and `n / 9` at right (screen 1 shows "YOUR YEAR IN BOOKS" and "PAPERWHITE").

## Navigation
Tap right two thirds: next. Tap left third: previous. Swipe left/right also. Tap on the footer hint triggers the same as next. Close with the KOReader Back gesture or a tap on the top-left corner. Screen 9 has two real buttons.

## 1 Intro
"2026" at 168 px (mockup) weight 900, tight tracking; "Wrapped" 84 px italic 800; one line of body copy; a row of 13 "book spines" (varied widths 22 to 34 and heights 66 to 120; solid, dithered or outlined) standing on a 3 px baseline rule. Year = the Wrapped year.

## 2 Hours
"This year you read for" / big total hours (168 px) + "hours" italic / "That is X days and Y hours of reading without sleeping." / 12 monthly bars (28 px wide, height proportional to hours; the biggest month solid black, others dithered with a 2 px top edge) with J F M A... letters under them / "<Month> was your biggest month, with N hours."

## 3 Top book
"Your most-read book"; the book cover large (210 x 300 mockup, with a hard offset shadow 8 px in #888). Use the REAL cover; fall back to a typographic cover (black block, inner paper-colored border, title in caps, dithered circle, author in caps) if there is none. Below: title (42 px 900), author italic; a 3-column stat strip with a 3 px top rule: time spent / pages / days to finish (vertical 2 px dividers).

## 4 Streak
"Your longest streak" / number of days (128 px) + "days" italic / "<Mon D> to <Mon D>, without missing a night." (generic wording if there is no start/end). Heatmap: 53 columns x 7 rows, 7 px cells, 1.5 px gaps, filling top-to-bottom per week, week starts on Sunday, first cell offset by the weekday of Jan 1. Five gray levels: #DAD7CD, #B5B2A8, #888, #444, #111 (by reading-time quintile among days read; none = lightest). Month letters row. Two stats below: "N of 365 days you opened a book" and "biggest single day".

## 5 Rhythm (archetype)
"That makes you a" / archetype name (80 px, 900 italic) / sentence with the key percentage and peak hour / 24 hourly bars (15 px wide, the peak hour solid, others dithered), axis labels 12 AM, 6 AM, 12 PM, 6 PM, 11 PM. Show the runner-up archetype as one small line ("also part: Marathon Reader") if its strength is above 0.6.

## 6 Top 5 books
Heading "Your top 5". Five rows separated by 2 px rules: rank (40 px 900), mini cover (42 x 60; real cover thumbnail, else a pattern block), title (20 px 800), author (14 px italic), a 7 px black bar whose length is proportional to time (the max = 190 px), time at right (Inter 700).

## 7 Top authors
Hero: monogram circle (84 px, black, with inner paper-colored ring, initials in 34 px 900) + author name (40 px 900, max 2 lines) + "Xh Ym across N books". Then ranks 2 to 5 as rows (rank 30 px, name 21 px 800, 7 px bar, time + "N books" at right). Authors come from KOReader's stored author strings; split multiple authors on newline; normalize case and whitespace; merge duplicates.

## 8 All covers (adaptive wall)
Heading "Every book you finished" and "N books". Show EVERY finished book's cover on this one screen, whether N is 1 or 150+. Algorithm (tested in `tests/`): available area W x H (mockup 456 x 440; derive from the screen); gap g = 10 if N <= 24, 5 if N <= 60, else 3 (scale to device); for each column count c from 1 to N compute rows r = ceil(N / c), width w = min((W - (c - 1) g) / c, ((H - (r - 1) g) / r) * 2/3, 120); choose the c with the largest w; cell = w x 1.5w; center the grid. For N = 100 this gives 13 columns and 8 rows. Cells use real covers (grayscale, dithered if needed) with a typographic fallback pattern. If N is above about 200, shrink the gap to 2 and allow tiny covers; never scroll.

## 9 Share
"Your Wrapped is ready." (44 px 900) + one line / QR code (25 modules, 7 px mockup modules, 3 px border) with a note beside it ("Your phone must be on the same Wi-Fi as your Kindle.") / credit block with a 2 px top rule: "Instagram @nadareadss" and "GitHub Noodle-dev08" (label 12 px gray, value 16 px 700) / two buttons 54 px tall: "Save to Kindle" (solid) and "Done" (outlined, 3 px). The QR in the mockup is illustrative; the real one encodes `http://<kindle-ip>:<port>/?k=<token>`.
"Save to Kindle" exports grayscale PNGs of screens 1 to 9 to `koreader/wrapped/exports/<year>/` (nice-to-have, milestone 5).

## Phone page (served by the Kindle, see `design/frames/10-...png`)
Dark charcoal (#1E1E1E) page, 390 px wide mockup. Header "KINDLE WRAPPED" + "Served by your Kindle". Headline "Your 2026 Wrapped is ready." + "9 story cards, made on your Kindle. Nothing was uploaded anywhere." A 5-column grid of 9 card thumbnails (9:16). A Stories (9:16) / Posts (4:5) switch above the grid (posts show as a 3 x 3 grid). Button "Save all 9 stories" / "Save all 9 posts" (Hot Pink #FF5CAD, dark text): on an iPhone it opens a sheet with every picture ready for press-and-hold > Save to Photos; elsewhere it downloads the nine PNGs; where a share sheet with files exists it uses that. Footer with a 2 px paper rule: "Made with Kindle Wrapped, built on a Paperwhite.", Instagram link, GitHub link, "Get it for your Kindle →" (pink) linking to the GitHub profile (or repo once public).

## Instagram story card (1080 x 1920, rendered in the browser with canvas; see `design/frames/11-...png`)
The e-ink screens are calm; the story cards are the loud, shareable version (Spotify Wrapped is the inspiration, not the template). Owner's brand palette: charcoal #1E1E1E, Paper #FFF6FA, gray #B4B4B4, Hot Pink #FF5CAD, Card Pink #FAC0DA, Ink #111111. Each card is a poster in one colour mood (hot pink, charcoal, card pink, paper) and neighbours differ. Motifs from the owner's style guide: hard offset shadows with no blur, pixel stars (white, ink outline, pink edge), plus sunbursts, halftone dots, outlined and echoed display type. Footer on every card: `@nadareadss` left, "KINDLE WRAPPED · year" right, above Instagram's reply bar; content stays between 64 and 548 units of the 360 x 640 grid.
1 Summary (hot pink): giant hours number with a paper shadow, three ticket boxes, most-read cover. 2 Hours (charcoal): a bookshelf, one spine per month, the biggest month pink with a star. 3 Top book (card pink): tilted cover in a sunburst, "No.1" badge, ink stats strip. 4 Streak (paper): giant number, twelve pixel month calendars (streak days pink). 5 Rhythm (charcoal): echoed archetype name, a 24-hour radial clock. 6 Top 5 (hot pink): outlined numerals, tilted covers. 7 Authors (paper): type poster, names shrinking by rank, monogram sticker. 8 Library (charcoal): pinned-up collage up to 16 books, then a grid. 9 Thanks (hot pink): "That was my year in books.", call-to-action ticket.

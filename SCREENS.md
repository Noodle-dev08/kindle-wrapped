# Screen specs

Reference images: `design/frames/*.png`. Exact markup: `design/source/*.dc.html`.
Mockup px x 2 = device px (mockup is 536x724, device is 1072x1448). Always derive sizes from the screen size.
All numbers in the mockups are SAMPLE DATA.

## Covers: real covers only
The covers in the reference frames are placeholders drawn for the mockup. In the product, every cover (screens 3, 6, 8, the phone page and the story cards) is the book's actual cover image, converted to grayscale for black-and-white e-ink screens and kept in color on colour e-ink screens, the phone and the story cards. The typographic pattern covers are only the fallback for a book that has no cover image at all.

## Visual language (e-ink)
The e-ink screens are the story cards (below) in grayscale: the same posters, moods and motifs, so the Kindle and the shared pictures look like one product. The original calm mockups in `design/frames/` are kept as history; the screens no longer follow them.
- Moods map the brand colours to gray by luminance (`ui/poster.lua`): **hot** = mid gray #B4 with ink text (Hot Pink), **night** = near black #1E with white text (charcoal), **blush** = light gray #DC (Card Pink), **paper** = white. Pink accents become gray #9A to #A8; pink shadows become gray.
- **Colour e-ink** (Kindle Colorsoft, Kobo Libra/Clara Colour, any KOReader device with colour on): the same screens in the cards' real colours. Both palettes live in `core/palette.lua`; the viewer picks the colour one when KOReader's own **Color rendering** is on and the framebuffer holds colour, so turning that setting off brings back the gray look. Moods: **hot** = Hot Pink #FF5CAD, **night** = charcoal #1E1E1E with pink shadows and accents, **blush** = Card Pink #FAC0DA, **paper** = white with pink shadows. Per-screen colours follow the cards: the streak days, the biggest month's spine and the rhythm clock's peak in Hot Pink, the other spines white / Card Pink / gray, typographic covers on Card Pink. Rules for colour e-ink, whose colour layer is coarser and paler than its black: colour goes on fills and shapes, never on small text (body and label text stays black, white or gray); ink and paper stay pure black and white.
- Motifs: 9 x 9 pixel stars, halftone dots growing toward a corner, sunburst rays, hard offset shadows (no blur), "tickets" (ink-bordered boxes with a hard shadow), giant black-weight numbers with a shadow copy, outlined numerals.
- Nothing is rotated (the Blitbuffer only turns in 90 degree steps): covers stand straight, with an ink or white frame and a hard shadow.
- Sizes are in card units: S = screen width / 360, the cards' grid. On a Paperwhite the content area is about 390 units tall, so the screens use the cards' compact (post-size) rules.
- Type: Literata Black / ExtraBold Italic / Black Italic for display, Literata for body, Inter for labels. Static TTFs; KOReader's Noto fonts are the fallback.
- Refresh: full refresh when entering or leaving a screen; no animation. Background motifs are drawn before the header, and the header labels are knocked out of them.

## Footer component (screens 1 to 9)
Left: 9 page dots (filled = current). Centre: `@nadareadss` (Inter 700). Right: the hint ("Tap to continue →", screen 1 "Tap to begin →", screen 9 "Home"). Top row: the section label in spaced capitals at left, "KINDLE WRAPPED · <year>" at right (screen 1 shows the device name, or "Sample data" in the off-device preview). Both rows take the mood's text colour.

## Navigation
Tap right two thirds: next. Tap left third: previous. Swipe left/right also. Close with the KOReader Back gesture or a tap on the top-left corner. Screen 9 has two real buttons.

## 1 Intro (hot)
Halftone corner and a white ring; "Your year in books"; the year as a giant number with a white shadow; "Wrapped." in italic with a star; one line of copy; a shelf of 13 spines (ink, white, gray) on an ink shelf with a star over the tallest.

## 2 Hours (night)
"This year you read for" / the hours (minutes under an hour) as a giant white number with a gray shadow + "hours." / "That is N days and M hours without sleeping." / a bookshelf, one spine per month, height by time, the biggest month white under a star, empty months as outlines / "<Month> was your biggest month: N hours."

## 3 Top book (blush)
Rays and a ring behind the real cover (ink frame, ink hard shadow), a "No.1" badge, two stars; title (2 lines max), author in italic; an ink strip with time spent / pages / days.

## 4 Streak (paper)
"Your longest streak" / giant number with a gray shadow + "days / in a row." / "<Mon D> to <Mon D>, every single day." / the year as 12 month calendars (4 x 3, weeks start on Sunday): read days in four grays by quartile of reading time, the streak in solid ink / "N of 365 days with a book" and "best day".

## 5 Rhythm (night)
"That makes you a" / the archetype in Black Italic (at most 2 lines) with an outlined gray echo / its sentence (up to 3 lines; whole trailing sentences are dropped before anything is cut) / runner-up line if the clock keeps a good size / a 24-hour clock: bars outward from a ring, the peak hour white, "PEAK" and the hour in the centre, MIDNIGHT / 6 AM / NOON / 6 PM around it.

## 6 Top 5 books (hot)
"Your top 5" (or "top 3", "top book") with a white shadow and a star; rows with outlined rank numerals, the real cover in an ink frame with a hard shadow, title (2 lines when rows are roomy), author, a time bar (the first white, the others ink) and the time at the right.

## 7 Top authors (paper)
"Your top authors" with a monogram sticker and star for the first; five names shrinking by rank (60 / 44 / 36 / 31 / 27 units), the first upright with a gray shadow, the rest in Black Italic; "time · N books" (or "N books finished", D22) on each rank line.

## 8 All covers (night)
Faint rays; "Every book you finished" / giant number + "books / finished."; every finished book's real cover on one screen with the adaptive wall below. Up to 16 books: white frames and gray hard shadows; up to 60: shadows only; more: plain. Wall algorithm (tested in `tests/`): gap g = 10 if N <= 24, 5 if N <= 60, else 3 (scaled); for each column count c, w = min((W - (c - 1) g) / c, ((H - (r - 1) g) / r) * 2/3, 120); the largest w wins; cell = w x 1.5w; centred; never scroll.

## 9 Share (hot)
"Your Wrapped / is ready." (the second line italic with a white shadow) and a star; "Scan this with your phone to save your story and post cards." / the QR in a white ticket with a hard shadow (its quiet zone), a note beside it / credits under a rule  / one "Done" button (an ink ticket). Your Wrapped stays in Tools > Reading Wrapped, so there is no separate save on the Kindle. The QR encodes `http://<kindle-ip>:<port>/?k=<token>`.

## Phone page (served by the Kindle, see `design/frames/10-...png`)
Dark charcoal (#1E1E1E) page, 390 px wide mockup. Header "KINDLE WRAPPED" + "Served by your Kindle". Headline "Your 2026 Wrapped is ready." + "10 cards, made on your Kindle. Nothing was uploaded anywhere." (the count comes from the card list). A 5-column grid of 10 card thumbnails. A Stories (9:16) / Posts (4:5) switch above the grid. Button "Save all 10 stories" / "Save all 10 posts" (Hot Pink #FF5CAD, dark text): on an iPhone it opens a sheet with every picture ready for press-and-hold > Save to Photos; elsewhere it downloads the PNGs; where a share sheet with files exists it uses that. Footer with a 2 px paper rule: "Made with Kindle Wrapped, built on a Paperwhite.", Instagram link, GitHub link, "Get it for your Kindle →" (pink) linking to the GitHub profile (or repo once public).

## Instagram story card (1080 x 1920, rendered in the browser with canvas; see `design/frames/11-...png`)
The e-ink screens are these posters in grayscale (see "Visual language (e-ink)"); the story cards are the colour version (Spotify Wrapped is the inspiration, not the template). Owner's brand palette: charcoal #1E1E1E, Paper #FFF6FA, gray #B4B4B4, Hot Pink #FF5CAD, Card Pink #FAC0DA, Ink #111111. Each card is a poster in one colour mood (hot pink, charcoal, card pink, paper) and neighbours differ. Motifs from the owner's style guide: hard offset shadows with no blur, pixel stars (white, ink outline, pink edge), plus sunbursts, halftone dots, outlined and echoed display type. Footer on every card: `@nadareadss` left, "KINDLE WRAPPED · year" right, above Instagram's reply bar; content stays between 64 and 548 units of the 360 x 640 grid.
0 Intro (charcoal): the cover slide, like the Kindle intro, so a story or carousel does not open on a bare number: "Welcome to my year in books", the year as a giant number with a pink shadow, "Wrapped." in pink with a star, one line of copy, a shelf of 13 spines in the brand tones. 1 Summary (hot pink): giant hours number with a paper shadow, three ticket boxes, most-read cover. 2 Hours (charcoal): a bookshelf, one spine per month, the biggest month pink with a star. 3 Top book (card pink): tilted cover in a sunburst, "No.1" badge, ink stats strip. 4 Streak (paper): giant number, twelve pixel month calendars (streak days pink). 5 Rhythm (charcoal): echoed archetype name, a 24-hour radial clock. 6 Top 5 (hot pink): outlined numerals, tilted covers. 7 Authors (paper): type poster, names shrinking by rank, monogram sticker. 8 Library (charcoal): pinned-up collage up to 16 books, then a grid. 9 Thanks (hot pink): "That was my year in books.", call-to-action ticket.

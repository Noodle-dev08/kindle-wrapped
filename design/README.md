# Design reference

> **Early mock-ups, kept to show the design process.** These calm black-and-white frames were the first design. The final product moved to bold poster-style story cards, drawn in grayscale on the Kindle: see the pictures in the [main README](../README.md).

`frames/` has PNG renders of every screen from the prototype (cropped from a screenshot, so low resolution, and the fonts fell back to a generic serif and sans because web fonts could not load there).
The real typefaces are **Literata** (serif, display and body) and **Inter** (labels). Both are open source (SIL OFL).

`source/` holds the exact markup of each screen (`*.dc.html`). These are the *design mockups*, not part of the product:
the inline styles give the exact sizes, colors and spacing, and the `renderVals()` scripts at the bottom show how sample data (heatmap, bars, cover grid, QR) was generated. They cannot be opened standalone.

Mockup scale: e-ink screens are drawn at 536x724, which is exactly HALF of the Paperwhite 4 screen (1072x1448). Multiply every px value by 2 for device pixels.
The Instagram story card is drawn at 360x640, which is 1/3 of the real 1080x1920 export. The phone page is drawn at 390x844 (CSS px).

Numbers shown in the mockups (142 hours, Frankenstein, Dostoevsky, etc.) are SAMPLE DATA, not real data.

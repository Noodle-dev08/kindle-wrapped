/*
 * Kindle Wrapped story cards: nine 1080 x 1920 canvases (Instagram story size).
 * Design: SCREENS.md "Instagram story card" and design/source/StoryCard.dc.html
 * (a 360 x 640 mockup, so every mockup px is S = 3 canvas px).
 * Card 1 is the summary card from the mockup; cards 2 to 9 reuse its frame with
 * one e-ink screen's content each. Real covers are drawn in color; a typographic
 * cover only appears for a book that has no cover image at all.
 * No dependencies, no network: the page hands in the data and loaded images.
 */
(function (global) {
  'use strict';

  var W = 1080, H = 1920, S = 3;
  // Brand palette (owner's style guide): charcoal, gray and pink. Hot Pink is the
  // accent; Card Pink + Ink are the typographic covers.
  var BG = '#1E1E1E', PAPER = '#FFF6FA', MUTED = '#B4B4B4', PINK = '#FF5CAD';
  var CARD = '#FAC0DA', INK = '#111111';
  var PAD_X = 28 * S, PAD_Y = 30 * S;
  var SERIF = '"Literata", Georgia, serif';
  var DISPLAY = '"Literata Display", "Literata", Georgia, serif';
  var SANS = '"Inter", "Helvetica Neue", Arial, sans-serif';
  var MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December'];

  // ---------------------------------------------------------------- helpers
  function setFont(ctx, family, size, weight, style) {
    ctx.font = (style || 'normal') + ' ' + (weight || 400) + ' ' + Math.round(size) + 'px ' + family;
  }

  // Letter-spaced text; uses ctx.letterSpacing where the browser has it.
  function spaced(ctx, text, x, y, em, align) {
    var px = parseFloat(ctx.font.match(/(\d+(?:\.\d+)?)px/)[1]) * (em || 0);
    var width = measure(ctx, text, em);
    var start = align === 'right' ? x - width : align === 'center' ? x - width / 2 : x;
    var saved = ctx.textAlign;
    ctx.textAlign = 'left';
    if (!px) {
      ctx.fillText(text, start, y);
    } else if ('letterSpacing' in ctx) {
      var old = ctx.letterSpacing;
      ctx.letterSpacing = px + 'px';
      ctx.fillText(text, start, y);
      // Chromium reports "" for the default and ignores "" on assignment, so restore to 0px.
      ctx.letterSpacing = old || '0px';
    } else {
      var cx = start;
      for (var i = 0; i < text.length; i++) {
        ctx.fillText(text[i], cx, y);
        cx += ctx.measureText(text[i]).width + px;
      }
    }
    ctx.textAlign = saved;
    return width;
  }

  function measure(ctx, text, em) {
    var px = parseFloat(ctx.font.match(/(\d+(?:\.\d+)?)px/)[1]) * (em || 0);
    return ctx.measureText(text).width + Math.max(0, text.length - 1) * px;
  }

  // Greedy word wrap; the last allowed line gets an ellipsis if text remains.
  function wrap(ctx, text, maxW, maxLines, em) {
    var words = String(text || '').split(/\s+/).filter(Boolean);
    var lines = [], line = '';
    for (var i = 0; i < words.length; i++) {
      var test = line ? line + ' ' + words[i] : words[i];
      if (measure(ctx, test, em) <= maxW || !line) {
        line = test;
      } else {
        lines.push(line);
        line = words[i];
      }
    }
    if (line) lines.push(line);
    if (maxLines && lines.length > maxLines) {
      // Fill the last line with as many characters as fit ("The Brothers Kar…", not "The…").
      var last = lines.slice(maxLines - 1).join(' ');
      lines = lines.slice(0, maxLines - 1);
      while (last.length > 1 && measure(ctx, last + '…', em) > maxW) last = last.slice(0, -1);
      lines.push(last.replace(/[\s,.:;–-]+$/, '') + '…');
    }
    return lines;
  }

  // Shrinks a font size until `text` fits in maxW.
  function fit(ctx, text, family, size, weight, style, maxW, em, min) {
    for (;;) {
      setFont(ctx, family, size, weight, style);
      if (measure(ctx, text, em) <= maxW || size <= (min || 20)) return size;
      size *= 0.94;
    }
  }

  function hm(seconds) {
    var m = Math.floor((seconds || 0) / 60), h = Math.floor(m / 60);
    if (h === 0) return (m % 60) + 'm';
    return h + 'h ' + String(m % 60).padStart(2, '0') + 'm';
  }
  function wholeHours(s) { return Math.floor((s || 0) / 3600 + 0.5); }
  function hourLabel(h) {
    if (h === null || h === undefined) return '–';
    var t = h % 12 === 0 ? 12 : h % 12;
    return t + ' ' + (h < 12 ? 'AM' : 'PM');
  }
  function plural(n, one, many) { return n + ' ' + (n === 1 ? one : (many || one + 's')); }
  function dateLong(s) {
    if (!s) return '';
    var p = s.split('-');
    return MONTHS[+p[1] - 1] + ' ' + (+p[2]);
  }
  function rect(ctx, x, y, w, h, color) { ctx.fillStyle = color; ctx.fillRect(x, y, w, h); }
  function arr(v) { return Array.isArray(v) ? v : []; }

  // Cover: the real image cropped to fill (object-fit: cover), else the typographic cover.
  function cover(ctx, book, img, x, y, w, h) {
    if (img && img.naturalWidth) {
      var s = Math.max(w / img.naturalWidth, h / img.naturalHeight);
      var sw = w / s, sh = h / s;
      var sx = (img.naturalWidth - sw) / 2, sy = (img.naturalHeight - sh) / 2;
      ctx.drawImage(img, sx, sy, sw, sh, x, y, w, h);
      return;
    }
    typoCover(ctx, book || {}, x, y, w, h);
  }

  // The typographic cover, same design as the e-ink one (ui/widgets/cover.lua):
  // a Card Pink sheet in a double frame, author in spaced caps, the title in italic,
  // and a dinkus (rule, diamond, rule) in ink. Medium sizes keep the
  // title; small ones show the title's first letter.
  function diamond(ctx, cx, cy, r, color) {
    ctx.fillStyle = color;
    ctx.beginPath();
    ctx.moveTo(cx, cy - r); ctx.lineTo(cx + r, cy); ctx.lineTo(cx, cy + r); ctx.lineTo(cx - r, cy);
    ctx.closePath(); ctx.fill();
  }
  function dinkus(ctx, cx, cy, width, r, line) {
    var arm = (width - 2 * r) / 2 - r;
    if (arm > 2) {
      rect(ctx, cx - 2 * r - arm, cy - line / 2, arm, line, 'rgba(17,17,17,0.55)');
      rect(ctx, cx + 2 * r, cy - line / 2, arm, line, 'rgba(17,17,17,0.55)');
    }
    diamond(ctx, cx, cy, r, INK);
  }
  function initial(title) {
    var t = String(title || '').trim();
    var m = t.match(/^(?:the|an?)\s+(.+)/i);
    var ch = Array.from(m ? m[1] : t)[0] || '?';
    return ch.toUpperCase();
  }
  // Largest size (from `size` down) where the title fits in maxLines lines of maxW.
  function fitTitle(ctx, title, size, maxW, maxLines, min) {
    for (;;) {
      setFont(ctx, DISPLAY, size, 800, 'italic');
      var all = wrap(ctx, title, maxW, 99);
      var widest = all.reduce(function (m, l) { return Math.max(m, ctx.measureText(l).width); }, 0);
      if ((all.length <= maxLines && widest <= maxW) || size * 0.92 < min) return size;
      size *= 0.92;
    }
  }
  function typoCover(ctx, book, x, y, w, h) {
    rect(ctx, x, y, w, h, CARD);
    var title = String(book.title || '') || 'Untitled';
    ctx.textAlign = 'left';
    if (w < 150) {
      // Small: the first letter, a diamond near the bottom.
      setFont(ctx, DISPLAY, w * 0.62, 800, 'italic');
      var letter = initial(title);
      ctx.fillStyle = INK;
      ctx.fillText(letter, x + (w - ctx.measureText(letter).width) / 2, y + h * 0.58);
      diamond(ctx, x + w / 2, y + h * 0.82, Math.max(2, w * 0.06), INK);
      return;
    }
    var k = w / 210, inset = 12 * k, line = Math.max(2, 2 * k);
    ctx.strokeStyle = INK;
    ctx.lineWidth = line;
    ctx.strokeRect(x + inset + line / 2, y + inset + line / 2, w - 2 * inset - line, h - 2 * inset - line);
    var gap = inset + line + Math.max(3, 4 * k);
    ctx.lineWidth = Math.max(1, k);
    ctx.strokeStyle = 'rgba(17,17,17,0.5)';
    ctx.strokeRect(x + gap, y + gap, w - 2 * gap, h - 2 * gap);
    var ix = x + gap, iw = w - 2 * gap, ih = h - 2 * gap, iy = y + gap, textW = iw - 24 * k;
    var large = w >= 260;
    if (large && book.author) {
      setFont(ctx, SANS, Math.max(12, 10 * k), 700);
      ctx.fillStyle = 'rgba(17,17,17,0.75)';
      var a = wrap(ctx, String(book.author).toUpperCase(), textW, 1, 0.22)[0] || '';
      spaced(ctx, a, x + w / 2, iy + 20 * k + 10 * k, 0.22, 'center');
    }
    var size = fitTitle(ctx, title, (large ? 30 : 36) * k, textW, 4, 12);
    var lines = wrap(ctx, title, textW, 4);
    var lh = size * 1.12, r = Math.max(4, 5 * k), space = 16 * k;
    var block = lines.length * lh + space + 2 * r;
    var ty = iy + (ih - block) / 2;
    ctx.fillStyle = INK;
    ctx.textAlign = 'center';
    lines.forEach(function (l, i) { ctx.fillText(l, x + w / 2, ty + size * 0.9 + i * lh); });
    ctx.textAlign = 'left';
    dinkus(ctx, x + w / 2, ty + lines.length * lh + space + r, iw * 0.5, r, Math.max(1.5, k));
  }

  // Same rules as core/layout.lua cover_wall (unit-tested there).
  function coverWall(n, area, unit) {
    var res = { cols: 0, rows: 0, w: 0, h: 0, cells: [] };
    if (n <= 0) return res;
    var gapMock = n <= 24 ? 10 : n <= 60 ? 5 : n <= 200 ? 3 : 2;
    var g = Math.max(1, Math.round(gapMock * unit)), maxW = 120 * unit;
    var bestC = 1, bestW = -1;
    for (var c = 1; c <= n; c++) {
      var r = Math.ceil(n / c);
      var w = Math.min((area.w - (c - 1) * g) / c, ((area.h - (r - 1) * g) / r) * 2 / 3, maxW);
      if (w > bestW + 1e-9 || (Math.abs(w - bestW) <= 1e-9 && c > bestC)) { bestC = c; bestW = w; }
    }
    var cols = bestC, rows = Math.ceil(n / cols);
    var cw = Math.max(1, Math.floor(bestW)), ch = Math.floor(cw * 1.5);
    var x0 = area.x + Math.floor((area.w - (cols * cw + (cols - 1) * g)) / 2);
    var y0 = area.y + Math.floor((area.h - (rows * ch + (rows - 1) * g)) / 2);
    for (var i = 0; i < n; i++) {
      res.cells.push({ x: x0 + (i % cols) * (cw + g), y: y0 + Math.floor(i / cols) * (ch + g), w: cw, h: ch });
    }
    res.cols = cols; res.rows = rows; res.w = cw; res.h = ch;
    return res;
  }

  // -------------------------------------------------------------- the frame
  function frame(ctx, data) {
    rect(ctx, 0, 0, W, H, BG);
    ctx.textBaseline = 'alphabetic';
    setFont(ctx, SANS, 11 * S, 700);
    ctx.fillStyle = PAPER;
    var top = PAD_Y + 11 * S;
    spaced(ctx, 'KINDLE WRAPPED', PAD_X, top, 0.22);
    ctx.fillStyle = PINK;
    spaced(ctx, String(data.year || ''), W - PAD_X, top, 0.22, 'right');

    var b = data.branding || {};
    var baseline = H - PAD_Y - 2 * S;
    var ruleY = baseline - 17 * S - 14 * S;
    rect(ctx, PAD_X, ruleY, W - 2 * PAD_X, 2 * S, PAPER);
    if (b.instagram) {
      setFont(ctx, SANS, 13 * S, 700);
      ctx.fillStyle = MUTED;
      ctx.fillText('Find me on Instagram', PAD_X, baseline);
      setFont(ctx, SANS, 17 * S, 700);
      ctx.fillStyle = PINK;
      spaced(ctx, '@' + b.instagram, W - PAD_X, baseline, 0, 'right');
    } else if (b.github) {
      setFont(ctx, SANS, 13 * S, 700);
      ctx.fillStyle = MUTED;
      ctx.fillText('Made with Kindle Wrapped', PAD_X, baseline);
    }
    // Content area between the top row and the footer rule.
    return { top: top + 26 * S, bottom: ruleY - 22 * S };
  }

  // CSS justify-content: space-between for blocks of known height.
  function stack(area, heights) {
    var used = heights.reduce(function (a, b) { return a + b; }, 0);
    var gap = heights.length > 1 ? (area.bottom - area.top - used) / (heights.length - 1) : 0;
    // Overlapping blocks are a layout bug; say so instead of drawing text on text.
    if (used > area.bottom - area.top && global.console) console.warn('card content overflows by ' + Math.round(used - (area.bottom - area.top)) + 'px');
    if (heights.length === 1) return [area.top + (area.bottom - area.top - used) / 2];
    var tops = [], y = area.top;
    for (var i = 0; i < heights.length; i++) { tops.push(Math.round(y)); y += heights[i] + gap; }
    return tops;
  }

  function lead(ctx, text, x, y) {
    setFont(ctx, SERIF, 22 * S, 400);
    ctx.fillStyle = PAPER;
    ctx.fillText(text, x, y + 22 * S);
  }

  function statRow(ctx, y, cells) {
    rect(ctx, PAD_X, y, W - 2 * PAD_X, 2 * S, PAPER);
    var colW = (W - 2 * PAD_X - 20 * S) / cells.length;
    for (var i = 0; i < cells.length; i++) {
      var x = PAD_X + i * (colW + 10 * S);
      var size = fit(ctx, cells[i][0], DISPLAY, 30 * S, 900, 'normal', colW, 0, 14 * S);
      ctx.fillStyle = PAPER;
      ctx.fillText(cells[i][0], x, y + 14 * S + 30 * S);
      setFont(ctx, SANS, 12 * S, 500);
      ctx.fillStyle = MUTED;
      ctx.fillText(cells[i][1], x, y + 14 * S + 30 * S + 20 * S);
      void size;
    }
  }
  var STAT_H = 14 * S + 30 * S + 24 * S;

  function bigNumber(ctx, value, unit, x, y, size, color) {
    size = fit(ctx, String(value), DISPLAY, size, 900, 'normal', W - 2 * PAD_X, -0.05, 60 * S);
    ctx.fillStyle = color || PINK;
    spaced(ctx, String(value), x - size * 0.02, y + size * 0.82, -0.05);
    if (unit) {
      setFont(ctx, DISPLAY, 30 * S, 800, 'italic');
      ctx.fillStyle = PAPER;
      ctx.fillText(unit, x, y + size * 0.95 + 30 * S);
    }
    return size * 0.95 + (unit ? 38 * S : 0);
  }

  // ---------------------------------------------------------------- cards
  var CARDS = [];

  // 1. Summary (the mockup card)
  CARDS.push({ name: 'summary', label: 'Your year', draw: function (ctx, d, img) {
    var area = frame(ctx, d);
    var top = arr(d.top_books)[0];
    var heroH = 22 * S + 8 * S + 150 * S * 0.95 + 38 * S;
    var bottomH = top ? 66 * S : 0;
    var tops = stack(area, top ? [heroH, STAT_H, bottomH] : [heroH, STAT_H]);
    lead(ctx, 'This year I read for', PAD_X, tops[0]);
    var hours = wholeHours(d.totals && d.totals.seconds);
    var mins = Math.floor(((d.totals && d.totals.seconds) || 0) / 60);
    var big = hours > 0 ? hours : mins, unit = hours > 0 ? (hours === 1 ? 'hour.' : 'hours.') : (mins === 1 ? 'minute.' : 'minutes.');
    bigNumber(ctx, big, unit, PAD_X, tops[0] + 30 * S, 150 * S);
    statRow(ctx, tops[1], [
      [String((d.totals && d.totals.books_finished) || 0), 'books finished'],
      [String((d.streak && d.streak.days) || 0), 'day streak'],
      [hourLabel(d.peak_hour), 'peak hour'],
    ]);
    if (top) {
      var y = tops[2];
      cover(ctx, top, img(top), PAD_X, y, 46 * S, 66 * S);
      setFont(ctx, SANS, 11 * S, 700);
      ctx.fillStyle = MUTED;
      spaced(ctx, 'MOST READ', PAD_X + 60 * S, y + 26 * S, 0.18);
      setFont(ctx, SERIF, 22 * S, 800);
      ctx.fillStyle = PAPER;
      ctx.fillText(wrap(ctx, top.title, W - 2 * PAD_X - 60 * S, 1)[0] || '', PAD_X + 60 * S, y + 54 * S);
    }
  } });

  // 2. Hours by month
  CARDS.push({ name: 'hours', label: 'Hours', draw: function (ctx, d) {
    var area = frame(ctx, d);
    var monthly = arr(d.monthly_seconds);
    var heroH = 22 * S + 8 * S + 150 * S * 0.95 + 38 * S;
    var chartH = 170 * S + 22 * S + 40 * S;
    var tops = stack(area, [heroH, chartH]);
    lead(ctx, 'My reading year', PAD_X, tops[0]);
    var hours = wholeHours(d.totals && d.totals.seconds);
    bigNumber(ctx, hours, hours === 1 ? 'hour.' : 'hours.', PAD_X, tops[0] + 30 * S, 150 * S);
    var max = Math.max.apply(null, monthly.concat([0])), topI = monthly.indexOf(max);
    var bw = 18 * S, step = (W - 2 * PAD_X - bw) / 11, y = tops[1], area_h = 170 * S;
    for (var m = 0; m < 12; m++) {
      var v = monthly[m] || 0, h = max > 0 && v > 0 ? Math.max(3 * S, Math.round(v / max * area_h)) : 0;
      rect(ctx, PAD_X + m * step, y + area_h - h, bw, h, m === topI ? PINK : PAPER);
      setFont(ctx, SANS, 12 * S, 700);
      ctx.fillStyle = MUTED;
      ctx.textAlign = 'center';
      ctx.fillText(MONTHS[m][0], PAD_X + m * step + bw / 2, y + area_h + 20 * S);
      ctx.textAlign = 'left';
    }
    if (max > 0) {
      setFont(ctx, SERIF, 17 * S, 400);
      ctx.fillStyle = PAPER;
      var secs = monthly[topI];
      var amount = secs >= 3600 ? plural(wholeHours(secs), 'hour') : plural(Math.floor(secs / 60), 'minute');
      ctx.fillText(MONTHS[topI] + ' was my biggest month: ' + amount + '.', PAD_X, y + area_h + 54 * S);
    }
  } });

  // 3. Top book
  CARDS.push({ name: 'top-book', label: 'Top book', draw: function (ctx, d, img) {
    var area = frame(ctx, d);
    var b = arr(d.top_books)[0];
    if (!b) return empty(ctx, area, 'My most-read book', 'Still choosing my first book of the year.');
    setFont(ctx, DISPLAY, 34 * S, 900);
    var titleLines = wrap(ctx, b.title, W - 2 * PAD_X, 2, -0.02);
    // The cover takes whatever height is left after text, stats and a minimum gap (max 300).
    var textH = 22 * S + 20 * S + 26 * S + titleLines.length * 36 * S + 30 * S;
    var ch = Math.min(300 * S, area.bottom - area.top - STAT_H - 28 * S - textH - 8 * S);
    var cw = Math.round(ch * 0.7);
    var heroH = textH + ch;
    var tops = stack(area, [heroH, STAT_H]);
    var y = tops[0];
    ctx.textAlign = 'center';
    setFont(ctx, SERIF, 22 * S, 400);
    ctx.fillStyle = PAPER;
    ctx.fillText('My most-read book', W / 2, y + 22 * S);
    y += 42 * S;
    var x = (W - cw) / 2;
    rect(ctx, x + 8 * S, y + 8 * S, cw, ch, PINK);   // the hard offset shadow, in accent
    cover(ctx, b, img(b), x, y, cw, ch);
    y += ch + 26 * S;
    setFont(ctx, DISPLAY, 34 * S, 900);
    ctx.fillStyle = PAPER;
    ctx.textAlign = 'left';
    for (var i = 0; i < titleLines.length; i++) spaced(ctx, titleLines[i], W / 2, y + 30 * S + i * 36 * S, -0.02, 'center');
    y += titleLines.length * 36 * S;
    setFont(ctx, SERIF, 17 * S, 400, 'italic');
    ctx.fillStyle = MUTED;
    ctx.textAlign = 'center';
    ctx.fillText(b.author || '', W / 2, y + 24 * S);
    ctx.textAlign = 'left';
    statRow(ctx, tops[1], [[hm(b.seconds), 'time spent'], [String(b.pages || 0), 'pages'],
      [String(b.days || 1), b.days === 1 ? 'day' : 'days']]);
  } });

  // 4. Streak + heatmap
  CARDS.push({ name: 'streak', label: 'Streak', draw: function (ctx, d) {
    var area = frame(ctx, d);
    var st = d.streak || { days: 0 };
    var heroH = 22 * S + 8 * S + 150 * S * 0.95 + 38 * S + 54 * S;
    var cols = 53, gap = 2 * S, cell = Math.floor((W - 2 * PAD_X - (cols - 1) * gap) / cols);
    var mapH = 7 * cell + 6 * gap;
    var tops = stack(area, [heroH, mapH, STAT_H]);
    lead(ctx, 'My longest streak', PAD_X, tops[0]);
    var h = bigNumber(ctx, st.days || 0, st.days === 1 ? 'day.' : 'days.', PAD_X, tops[0] + 30 * S, 150 * S);
    setFont(ctx, SERIF, 17 * S, 400);
    ctx.fillStyle = MUTED;
    var line = st.days >= 2 ? dateLong(st.start) + ' to ' + dateLong(st['end']) + ', every single day.' :
      st.days === 1 ? 'Every streak starts with one day.' : '';
    wrap(ctx, line, W - 2 * PAD_X, 2).forEach(function (l, i) { ctx.fillText(l, PAD_X, tops[0] + 30 * S + h + 24 * S + i * 24 * S); });
    heatmap(ctx, d, PAD_X, tops[1], cell, gap);
    var biggest = d.biggest_day;
    statRow(ctx, tops[2], [[String((d.totals && d.totals.days_read) || 0) + ' / ' + (d.days_in_year || 365), 'days with a book'],
      [biggest ? hm(biggest.seconds) : '–', 'biggest single day']]);
  } });

  function heatmap(ctx, d, x0, y0, cell, gap) {
    var year = d.year, first = new Date(Date.UTC(year, 0, 1));
    var offset = first.getUTCDay();
    var days = (year % 4 === 0 && year % 100 !== 0) || year % 400 === 0 ? 366 : 365;
    var read = {}, secs = [];
    arr(d.heatmap).forEach(function (r) { read[r.date] = r.seconds; secs.push(r.seconds); });
    secs.sort(function (a, b) { return a - b; });
    var inStreak = {};
    if (d.streak && d.streak.start) {
      var s = Date.parse(d.streak.start + 'T00:00:00Z');
      for (var k = 0; k < d.streak.days; k++) inStreak[new Date(s + k * 864e5).toISOString().slice(0, 10)] = true;
    }
    var alphas = [0.12, 0.3, 0.5, 0.75, 1];
    for (var i = 0; i < days; i++) {
      var date = new Date(first.getTime() + i * 864e5).toISOString().slice(0, 10);
      var slot = offset + i, col = Math.floor(slot / 7), row = slot % 7;
      var v = read[date], lvl = 0;
      if (v !== undefined) {
        var lo = 0, hi = secs.length;     // upper bound, as core/layout.lua heat_levels
        while (lo < hi) { var mid = (lo + hi) >> 1; if (secs[mid] <= v) lo = mid + 1; else hi = mid; }
        lvl = Math.ceil(lo * 4 / secs.length);
      }
      ctx.globalAlpha = alphas[lvl];
      rect(ctx, x0 + col * (cell + gap), y0 + row * (cell + gap), cell, cell, inStreak[date] ? PINK : PAPER);
    }
    ctx.globalAlpha = 1;
  }

  // 5. Archetype + hourly bars
  CARDS.push({ name: 'rhythm', label: 'Rhythm', draw: function (ctx, d) {
    var area = frame(ctx, d);
    var a = d.archetype || {};
    var name = a.name || 'Reader';
    var size = fit(ctx, name, DISPLAY, 92 * S, 900, 'italic', W - 2 * PAD_X, -0.03, 54 * S);
    var nameLines = measure(ctx, name, -0.03) > W - 2 * PAD_X ? wrap(ctx, name, W - 2 * PAD_X, 2, -0.03) : [name];
    setFont(ctx, SERIF, 19 * S, 400);
    var detail = String(a.detail || '').replace(/(\d) ([AP]M)/g, '$1 $2');
    var body = wrap(ctx, detail, W - 2 * PAD_X, 4);
    var heroH = 22 * S + 12 * S + nameLines.length * size + 16 * S + body.length * 27 * S + (a.runner_up ? 34 * S : 0);
    var chartH = 150 * S + 26 * S;
    var tops = stack(area, [heroH, chartH]);
    lead(ctx, a.key === 'getting_started' ? 'So far, I am' : 'Turns out I am a', PAD_X, tops[0]);
    var y = tops[0] + 34 * S;
    setFont(ctx, DISPLAY, size, 900, 'italic');
    ctx.fillStyle = PINK;
    for (var i = 0; i < nameLines.length; i++) spaced(ctx, nameLines[i], PAD_X, y + size * 0.85 + i * size, -0.03);
    y += nameLines.length * size + 16 * S;
    setFont(ctx, SERIF, 19 * S, 400);
    ctx.fillStyle = PAPER;
    for (var j = 0; j < body.length; j++) ctx.fillText(body[j], PAD_X, y + 20 * S + j * 27 * S);
    y += body.length * 27 * S;
    if (a.runner_up) {
      setFont(ctx, SERIF, 16 * S, 400, 'italic');
      ctx.fillStyle = MUTED;
      ctx.fillText('Also a bit of a ' + a.runner_up + '.', PAD_X, y + 28 * S);
    }
    var hourly = arr(d.hourly_seconds), max = Math.max.apply(null, hourly.concat([0]));
    var bw = 26, step = (W - 2 * PAD_X - bw) / 23, base = tops[1] + 150 * S;
    for (var hh = 0; hh < 24; hh++) {
      var v = hourly[hh] || 0, bh = max > 0 && v > 0 ? Math.max(2 * S, Math.round(v / max * 146 * S)) : 0;
      rect(ctx, PAD_X + hh * step, base - bh, bw, bh, hh === d.peak_hour ? PINK : PAPER);
    }
    rect(ctx, PAD_X, base, W - 2 * PAD_X, 2 * S, PAPER);
    setFont(ctx, SANS, 12 * S, 700);
    ctx.fillStyle = MUTED;
    [[0, 'left'], [6, 'center'], [12, 'center'], [18, 'center'], [23, 'right']].forEach(function (p) {
      var x = p[1] === 'left' ? PAD_X : p[1] === 'right' ? W - PAD_X : PAD_X + p[0] * step + bw / 2;
      ctx.textAlign = p[1];
      ctx.fillText(hourLabel(p[0]), x, base + 22 * S);
    });
    ctx.textAlign = 'left';
  } });

  // 6. Top 5 books
  CARDS.push({ name: 'top-5', label: 'Top 5', draw: function (ctx, d, img) {
    var area = frame(ctx, d);
    var books = arr(d.top_books).slice(0, 5);
    if (!books.length) return empty(ctx, area, 'My top 5', 'My favourite books of the year will line up here.');
    // Rows share the space left under the heading (max 112); roomy rows let titles take 2 lines.
    var rule = 2 * S, headH = 44 * S, headGap = 32 * S;
    var avail = area.bottom - area.top - headH - headGap - (books.length - 1) * rule;
    var rowH = Math.min(112 * S, Math.floor(avail / books.length));
    var titleMax = rowH >= 104 * S ? 2 : 1;
    var listH = books.length * rowH + (books.length - 1) * rule;
    var top = stack(area, [headH + headGap + listH])[0];
    setFont(ctx, DISPLAY, 40 * S, 900);
    ctx.fillStyle = PAPER;
    spaced(ctx, books.length === 1 ? 'My top book' : 'My top ' + books.length, PAD_X, top + 36 * S, -0.02);
    var y = top + headH + headGap, max = Math.max(1, books[0].seconds || 1);
    books.forEach(function (b, i) {
      setFont(ctx, DISPLAY, 34 * S, 900);
      ctx.fillStyle = PINK;
      ctx.fillText(String(i + 1), PAD_X, y + rowH / 2 + 12 * S);
      var cx = PAD_X + 34 * S, cw = 46 * S, ch = 66 * S;
      cover(ctx, b, img(b), cx, y + (rowH - ch) / 2, cw, ch);
      setFont(ctx, SANS, 15 * S, 700);
      var time = hm(b.seconds), timeW = ctx.measureText(time).width;
      var tx = cx + cw + 14 * S, tw = W - PAD_X - timeW - 14 * S - tx;
      setFont(ctx, SERIF, 19 * S, 800);
      var title = wrap(ctx, b.title, tw, titleMax);
      // The text block (title, author, bar) is centred in the row.
      var blockH = title.length * 23 * S + 22 * S + 12 * S;
      var ty = y + (rowH - blockH) / 2 + 17 * S;
      ctx.fillStyle = PAPER;
      title.forEach(function (l, k) { ctx.fillText(l, tx, ty + k * 23 * S); });
      ty += (title.length - 1) * 23 * S;
      setFont(ctx, SERIF, 14 * S, 400, 'italic');
      ctx.fillStyle = MUTED;
      ctx.fillText(wrap(ctx, b.author || '', tw, 1)[0] || '', tx, ty + 22 * S);
      rect(ctx, tx, ty + 32 * S, Math.max(4 * S, (b.seconds || 0) / max * Math.min(tw, 190 * S)), 6 * S, PAPER);
      setFont(ctx, SANS, 15 * S, 700);
      ctx.fillStyle = PAPER;
      ctx.textAlign = 'right';
      ctx.fillText(time, W - PAD_X, y + rowH / 2 + 6 * S);
      ctx.textAlign = 'left';
      y += rowH;
      if (i < books.length - 1) { rect(ctx, PAD_X, y, W - 2 * PAD_X, rule, 'rgba(255,246,250,0.35)'); y += rule; }
    });
  } });

  // 7. Top authors
  CARDS.push({ name: 'authors', label: 'Authors', draw: function (ctx, d) {
    var area = frame(ctx, d);
    var authors = arr(d.top_authors).slice(0, 5);
    if (!authors.length) return empty(ctx, area, 'My top author', 'The writers I spend the most time with will show up here.');
    var hero = authors[0], rest = authors.slice(1);
    var heroH = 22 * S + 20 * S + 96 * S + 20 * S + 90 * S;
    var rowH = 56 * S;   // hero + 4 rows must fit the 488-unit content area
    var tops = stack(area, rest.length ? [heroH, rest.length * rowH] : [heroH]);
    lead(ctx, 'My top author', PAD_X, tops[0]);
    var cy = tops[0] + 42 * S + 48 * S, r = 48 * S;
    ctx.fillStyle = PINK;
    ctx.beginPath(); ctx.arc(PAD_X + r, cy, r, 0, 7); ctx.fill();
    ctx.strokeStyle = BG; ctx.lineWidth = 2 * S;
    ctx.beginPath(); ctx.arc(PAD_X + r, cy, r - 5 * S, 0, 7); ctx.stroke();
    var initials = String(hero.name || '?').split(/[\s.]+/).filter(Boolean);
    initials = (initials[0] || '?')[0] + (initials.length > 1 ? initials[initials.length - 1][0] : '');
    setFont(ctx, DISPLAY, 36 * S, 900);
    ctx.fillStyle = BG;
    ctx.textAlign = 'center';
    ctx.fillText(initials.toUpperCase(), PAD_X + r, cy + 13 * S);
    ctx.textAlign = 'left';
    var y = tops[0] + 42 * S + 96 * S + 20 * S;
    var size = fit(ctx, hero.name || '', DISPLAY, 46 * S, 900, 'normal', W - 2 * PAD_X, -0.02, 28 * S);
    ctx.fillStyle = PAPER;
    spaced(ctx, wrap(ctx, hero.name || '', W - 2 * PAD_X, 1, -0.02)[0] || '', PAD_X, y + size * 0.85, -0.02);
    setFont(ctx, SERIF, 18 * S, 400);
    ctx.fillStyle = MUTED;
    // Authors of books finished outside KOReader's statistics have no time (D22).
    var timed = function (a) { return (a.seconds || 0) >= 60; };
    ctx.fillText(timed(hero) ? hm(hero.seconds) + ' across ' + plural(hero.books || 0, 'book')
                             : plural(hero.books || 0, 'book') + ' finished', PAD_X, y + size + 30 * S);
    if (!rest.length) return;
    y = tops[1];
    var max = Math.max(1, hero.seconds || 1);
    rest.forEach(function (a, i) {
      rect(ctx, PAD_X, y, W - 2 * PAD_X, 2 * S, 'rgba(255,246,250,0.35)');
      setFont(ctx, DISPLAY, 26 * S, 900);
      ctx.fillStyle = PINK;
      ctx.fillText(String(i + 2), PAD_X, y + 38 * S);
      var nx = PAD_X + 34 * S, nw = W - PAD_X - 100 * S - nx;
      setFont(ctx, SERIF, 19 * S, 800);
      ctx.fillStyle = PAPER;
      ctx.fillText(wrap(ctx, a.name || '', nw, 1)[0] || '', nx, y + 30 * S);
      ctx.textAlign = 'right';
      if (timed(a)) {
        rect(ctx, nx, y + 40 * S, Math.max(4 * S, a.seconds / max * Math.min(nw, 230 * S)), 6 * S, PAPER);
        setFont(ctx, SANS, 15 * S, 700);
        ctx.fillText(hm(a.seconds), W - PAD_X, y + 28 * S);
        setFont(ctx, SANS, 12 * S, 500);
        ctx.fillStyle = MUTED;
        ctx.fillText(plural(a.books || 0, 'book'), W - PAD_X, y + 46 * S);
      } else {
        setFont(ctx, SANS, 12 * S, 500);
        ctx.fillStyle = MUTED;
        ctx.fillText(plural(a.books || 0, 'book'), W - PAD_X, y + 36 * S);
      }
      ctx.textAlign = 'left';
      y += rowH;
    });
  } });

  // 8. Library wall
  CARDS.push({ name: 'library', label: 'Library', draw: function (ctx, d, img) {
    var area = frame(ctx, d);
    var books = arr(d.library);
    lead(ctx, 'Every book I finished', PAD_X, area.top);
    setFont(ctx, DISPLAY, 44 * S, 900);
    ctx.fillStyle = PINK;
    spaced(ctx, plural(books.length, 'book'), PAD_X, area.top + 22 * S + 48 * S, -0.02);
    var wallTop = area.top + 22 * S + 70 * S;
    if (!books.length) {
      setFont(ctx, SERIF, 20 * S, 400, 'italic');
      ctx.fillStyle = MUTED;
      ctx.fillText('The year is not over yet.', PAD_X, (wallTop + area.bottom) / 2);
      return;
    }
    var wall = coverWall(books.length, { x: PAD_X, y: wallTop, w: W - 2 * PAD_X, h: area.bottom - wallTop }, S * 0.95);
    wall.cells.forEach(function (c, i) { cover(ctx, books[i], img(books[i]), c.x, c.y, c.w, c.h); });
  } });

  // 9. Thanks / call to action
  CARDS.push({ name: 'thanks', label: 'Thanks', draw: function (ctx, d) {
    var area = frame(ctx, d);
    var b = d.branding || {};
    setFont(ctx, DISPLAY, 64 * S, 900);
    var title = wrap(ctx, 'That was my year in books.', W - 2 * PAD_X, 4, -0.03);
    setFont(ctx, SERIF, 19 * S, 400);
    var body = wrap(ctx, 'Made on my Kindle with Kindle Wrapped. It reads KOReader’s own statistics on the device, and nothing is uploaded anywhere.', W - 2 * PAD_X, 5);
    var textH = title.length * 64 * S + 24 * S + body.length * 28 * S;
    var ctaH = 2 * S + 20 * S + 30 * S + 24 * S + 28 * S;
    var tops = stack(area, [textH, ctaH]);
    setFont(ctx, DISPLAY, 64 * S, 900);
    ctx.fillStyle = PAPER;
    title.forEach(function (l, i) { spaced(ctx, l, PAD_X, tops[0] + 56 * S + i * 64 * S, -0.03); });
    setFont(ctx, SERIF, 19 * S, 400);
    ctx.fillStyle = MUTED;
    body.forEach(function (l, i) { ctx.fillText(l, PAD_X, tops[0] + title.length * 64 * S + 24 * S + 20 * S + i * 28 * S); });
    var y = tops[1];
    rect(ctx, PAD_X, y, W - 2 * PAD_X, 2 * S, PINK);
    setFont(ctx, SANS, 22 * S, 700);
    ctx.fillStyle = PINK;
    ctx.fillText('Get it for your Kindle →', PAD_X, y + 20 * S + 24 * S);
    setFont(ctx, SANS, 15 * S, 500);
    ctx.fillStyle = PAPER;
    var url = String(b.project_url || (b.github ? 'https://github.com/' + b.github : '')).replace(/^https?:\/\//, '');
    ctx.fillText(url, PAD_X, y + 20 * S + 30 * S + 26 * S);
    if (b.display_name) {
      ctx.fillStyle = MUTED;
      ctx.textAlign = 'right';
      ctx.fillText(b.display_name, W - PAD_X, y + 20 * S + 30 * S + 26 * S);
      ctx.textAlign = 'left';
    }
  } });

  function empty(ctx, area, heading, text) {
    var tops = stack(area, [22 * S, 80 * S]);
    lead(ctx, heading, PAD_X, tops[0]);
    setFont(ctx, SERIF, 24 * S, 400, 'italic');
    ctx.fillStyle = MUTED;
    wrap(ctx, text, W - 2 * PAD_X, 3).forEach(function (l, i) { ctx.fillText(l, PAD_X, tops[1] + 24 * S + i * 34 * S); });
  }

  // ------------------------------------------------------------------ API
  global.WrappedCards = {
    WIDTH: W, HEIGHT: H,
    list: CARDS.map(function (c) { return { name: c.name, label: c.label }; }),
    // Draws card n (1-based). covers: { cover_key: HTMLImageElement }.
    draw: function (canvas, n, data, covers) {
      canvas.width = W; canvas.height = H;
      var ctx = canvas.getContext('2d');
      var img = function (book) { return book && covers ? covers[book.cover_key] : null; };
      ctx.save();
      try { CARDS[n - 1].draw(ctx, data, img); } finally { ctx.restore(); }
    },
    _coverWall: coverWall,
  };
})(typeof window !== 'undefined' ? window : this);

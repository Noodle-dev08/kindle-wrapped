/*
 * Kindle Wrapped phone page. Served by the Kindle over the local network
 * (wrapped/share/server.lua); everything it needs comes from the Kindle.
 * Flow: read the token from the URL, load fonts, fetch wrapped.json and the
 * real covers, draw the nine cards (cards.js), offer save and share.
 * Plain http on a LAN is not a "secure context", so the Web Share API with files
 * is missing on phones. "Save all" therefore downloads ONE zip file (one
 * approval instead of nine); where the share sheet does exist it is used instead
 * (iPhone: "Save 9 Images"). Instagram has no web upload, so its button just
 * opens the app's story camera, where the saved cards can be picked.
 */
(function () {
  'use strict';

  var $ = function (id) { return document.getElementById(id); };
  var token = new URLSearchParams(location.search).get('k') || '';
  var q = '?k=' + encodeURIComponent(token);
  var cards = [];          // { name, label, blob, url }
  var current = 0;
  var data = null;

  var FONTS = [
    ['Literata', 'Literata-Regular.ttf', { weight: '400' }],
    ['Literata', 'Literata-Italic.ttf', { weight: '400', style: 'italic' }],
    ['Literata', 'Literata-ExtraBold.ttf', { weight: '800' }],
    ['Literata Display', 'Literata72pt-Black.ttf', { weight: '900' }],
    ['Literata Display', 'Literata72pt-ExtraBoldItalic.ttf', { weight: '800', style: 'italic' }],
    ['Literata Display', 'Literata72pt-BlackItalic.ttf', { weight: '900', style: 'italic' }],
    ['Inter', 'Inter-Medium.ttf', { weight: '500' }],
    ['Inter', 'Inter-Bold.ttf', { weight: '700' }],
  ];

  // Canvas only uses a web font once it is loaded, so load them explicitly.
  function loadFonts() {
    if (!window.FontFace || !document.fonts) return Promise.resolve();
    return Promise.all(FONTS.map(function (f) {
      var face = new FontFace(f[0], 'url(/fonts/' + f[1] + ')', f[2]);
      return face.load().then(function (loaded) { document.fonts.add(loaded); }, function () {});
    }));
  }

  function loadData() {
    return fetch('/wrapped.json' + q, { cache: 'no-store' }).then(function (r) {
      if (r.status === 403) throw new Error('expired');
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return r.json();
    });
  }

  function loadImage(src) {
    return new Promise(function (resolve) {
      var img = new Image();
      img.onload = function () { resolve(img); };
      img.onerror = function () { resolve(null); };
      img.src = src;
    });
  }

  // Only the covers the Kindle said it has (data.covers); the rest get the typographic cover.
  function loadCovers(d) {
    var have = d.covers && !Array.isArray(d.covers) ? d.covers : {};
    var keys = {};
    (d.top_books || []).concat(d.library || []).forEach(function (b) {
      if (b && b.cover_key && have[b.cover_key]) keys[b.cover_key] = true;
    });
    var out = {};
    return Promise.all(Object.keys(keys).map(function (key) {
      return loadImage('/cover/' + key + '.jpg' + q).then(function (img) { if (img) out[key] = img; });
    })).then(function () { return out; });
  }

  function toBlob(canvas) {
    return new Promise(function (resolve) {
      if (canvas.toBlob) canvas.toBlob(resolve, 'image/png');
      else fetch(canvas.toDataURL('image/png')).then(function (r) { return r.blob(); }).then(resolve);
    });
  }

  function fileName(i) {
    return 'kindle-wrapped-' + (data && data.year || '') + '-' + String(i + 1).padStart(2, '0') + '-' +
      cards[i].name + '.png';
  }

  function renderCards(d, covers) {
    var grid = $('grid');
    grid.innerHTML = '';
    var list = window.WrappedCards.list;
    var tiles = list.map(function (c, i) {
      var b = document.createElement('button');
      b.type = 'button';
      b.className = 'card loading';
      b.setAttribute('aria-label', 'Card ' + (i + 1) + ': ' + c.label);
      b.innerHTML = '<span class="n">' + (i + 1) + '</span>';
      b.addEventListener('click', function () { if (cards[i] && cards[i].url) openViewer(i); });
      grid.appendChild(b);
      return b;
    });
    // One card at a time, yielding between them, so the page stays responsive.
    var i = 0;
    function next() {
      if (i >= list.length) return Promise.resolve();
      var n = i;
      var canvas = document.createElement('canvas');
      try {
        window.WrappedCards.draw(canvas, n + 1, d, covers);
      } catch (e) {
        console.error('card', n + 1, e);
      }
      return toBlob(canvas).then(function (blob) {
        var url = URL.createObjectURL(blob);
        cards[n] = { name: list[n].name, label: list[n].label, blob: blob, url: url };
        var img = document.createElement('img');
        img.alt = 'Card ' + (n + 1) + ': ' + list[n].label;
        img.src = url;
        tiles[n].classList.remove('loading');
        tiles[n].appendChild(img);
        i++;
        return new Promise(function (r) { setTimeout(r, 0); }).then(next);
      });
    }
    return next();
  }

  // ------------------------------------------------------------- viewer
  // For tests in the browser console.
  window.__wrappedZip = function (files) { return zip(files, new Date(2026, 0, 1)); };

  function openViewer(i) {
    current = i;
    $('big').src = cards[i].url;
    $('big').alt = 'Card ' + (i + 1) + ': ' + cards[i].label;
    $('download').href = cards[i].url;
    $('download').setAttribute('download', fileName(i));
    $('viewer').hidden = false;
  }
  function step(delta) { openViewer((current + delta + cards.length) % cards.length); }
  $('close').addEventListener('click', function () { $('viewer').hidden = true; });
  $('prev').addEventListener('click', function () { step(-1); });
  $('next').addEventListener('click', function () { step(1); });
  document.addEventListener('keydown', function (e) {
    if ($('viewer').hidden) return;
    if (e.key === 'Escape') $('viewer').hidden = true;
    if (e.key === 'ArrowLeft') step(-1);
    if (e.key === 'ArrowRight') step(1);
  });

  // ------------------------------------------------------------- zip
  // A minimal "stored" (uncompressed) zip: PNGs are already compressed.
  var CRC_TABLE = (function () {
    var t = [];
    for (var n = 0; n < 256; n++) {
      var c = n;
      for (var k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1;
      t[n] = c >>> 0;
    }
    return t;
  })();
  function crc32(bytes) {
    var c = 0xFFFFFFFF;
    for (var i = 0; i < bytes.length; i++) c = CRC_TABLE[(c ^ bytes[i]) & 255] ^ (c >>> 8);
    return (c ^ 0xFFFFFFFF) >>> 0;
  }
  // files: [{ name, bytes: Uint8Array }] -> Blob (application/zip)
  function zip(files, when) {
    when = when || new Date();
    var time = (when.getHours() << 11) | (when.getMinutes() << 5) | (when.getSeconds() >> 1);
    var date = ((when.getFullYear() - 1980) << 9) | ((when.getMonth() + 1) << 5) | when.getDate();
    var parts = [], central = [], offset = 0;
    function header(size) { var v = new DataView(new ArrayBuffer(size)); return v; }
    files.forEach(function (f) {
      var name = new TextEncoder().encode(f.name), crc = crc32(f.bytes), n = f.bytes.length;
      var h = header(30);
      h.setUint32(0, 0x04034b50, true); h.setUint16(4, 20, true); h.setUint16(6, 0x0800, true);
      h.setUint16(8, 0, true); h.setUint16(10, time, true); h.setUint16(12, date, true);
      h.setUint32(14, crc, true); h.setUint32(18, n, true); h.setUint32(22, n, true);
      h.setUint16(26, name.length, true); h.setUint16(28, 0, true);
      var c = header(46);
      c.setUint32(0, 0x02014b50, true); c.setUint16(4, 20, true); c.setUint16(6, 20, true);
      c.setUint16(8, 0x0800, true); c.setUint16(10, 0, true); c.setUint16(12, time, true);
      c.setUint16(14, date, true); c.setUint32(16, crc, true); c.setUint32(20, n, true);
      c.setUint32(24, n, true); c.setUint16(28, name.length, true); c.setUint32(42, offset, true);
      parts.push(h.buffer, name, f.bytes);
      central.push(c.buffer, name);
      offset += 30 + name.length + n;
    });
    var size = central.reduce(function (s, p) { return s + p.byteLength; }, 0);
    var e = header(22);
    e.setUint32(0, 0x06054b50, true); e.setUint16(8, files.length, true); e.setUint16(10, files.length, true);
    e.setUint32(12, size, true); e.setUint32(16, offset, true);
    return new Blob(parts.concat(central, [e.buffer]), { type: 'application/zip' });
  }

  // ------------------------------------------------------------- actions
  function shareFiles() {
    return cards.map(function (c, i) { return new File([c.blob], fileName(i), { type: 'image/png' }); });
  }
  function canShareFiles(files) {
    try { return !!(navigator.share && navigator.canShare && window.File && navigator.canShare({ files: files })); }
    catch (e) { return false; }
  }

  function download(url, name) {
    var a = document.createElement('a');
    a.href = url;
    a.download = name;
    document.body.appendChild(a);
    a.click();
    a.remove();
  }

  function saveAll() {
    var files = shareFiles();
    if (canShareFiles(files)) {
      navigator.share({ files: files, title: 'My Kindle Wrapped' }).catch(function () {});
      return;
    }
    $('save').disabled = true;
    Promise.all(cards.map(function (c) { return new Response(c.blob).arrayBuffer(); })).then(function (bufs) {
      var blob = zip(bufs.map(function (b, i) { return { name: fileName(i), bytes: new Uint8Array(b) }; }));
      var url = URL.createObjectURL(blob);
      download(url, 'kindle-wrapped-' + (data && data.year || '') + '.zip');
      setTimeout(function () { URL.revokeObjectURL(url); }, 60000);
    }).catch(function (e) { console.error('zip', e); }).then(function () { $('save').disabled = false; });
  }

  var MOBILE = /iPhone|iPad|iPod|Android/i.test(navigator.userAgent);
  var IOS = /iPhone|iPad|iPod/i.test(navigator.userAgent);

  function setupActions() {
    var sheet = canShareFiles(shareFiles());
    $('hint').textContent = sheet ?
      'Save all opens your share sheet: choose Save Images. Or tap a card, then press and hold it.' :
      IOS ? 'Save all downloads one zip file. Open it in Files, select the 9 pictures, then Share and Save Images. For one card, tap it, then press and hold the picture.' :
      'Save all downloads one zip file with the 9 pictures. For one card, tap it, then press and hold the picture.';
    // Instagram: open the story camera, where saved cards are one swipe away.
    if (MOBILE) {
      $('share').hidden = false;
      $('share').addEventListener('click', function () { location.href = 'instagram://story-camera'; });
    }
    if (sheet) {
      $('share-one').hidden = false;
      $('share-one').addEventListener('click', function () {
        var f = new File([cards[current].blob], fileName(current), { type: 'image/png' });
        navigator.share({ files: [f] }).catch(function () {});
      });
    }
  }

  // -------------------------------------------------------------- footer
  function footer(b) {
    b = b || {};
    var links = $('links');
    links.innerHTML = '';
    function add(label, text, href) {
      var a = document.createElement('a');
      a.href = href;
      a.rel = 'noopener';
      var s = document.createElement('span');
      s.textContent = label;
      a.appendChild(s);
      a.appendChild(document.createTextNode(text));
      links.appendChild(a);
    }
    if (b.instagram) add('Instagram', '@' + b.instagram, 'https://instagram.com/' + encodeURIComponent(b.instagram));
    if (b.github) add('GitHub', b.github, 'https://github.com/' + encodeURIComponent(b.github));
    if (b.display_name) {
      var p = document.createElement('p');
      p.className = 'muted';
      p.textContent = 'By ' + b.display_name;
      links.appendChild(p);
    }
    if (b.project_url) $('get').href = b.project_url;
  }

  function fail(err) {
    document.body.classList.add('error');
    $('headline').textContent = err && err.message === 'expired' ?
      'This link has expired.' : 'Could not load your Wrapped.';
    $('sub').textContent = err && err.message === 'expired' ?
      'Open the Share screen on your Kindle and scan the new code.' :
      'Check that your phone is on the same Wi-Fi as your Kindle, and that the Share screen is still open.';
    $('hint').hidden = true;
  }

  Promise.all([loadFonts(), loadData()]).then(function (res) {
    data = res[1];
    footer(data.branding);
    $('headline').textContent = 'Your ' + (data.year || '') + ' Wrapped is ready.';
    if (data.demo) $('sub').textContent = 'Sample data: 9 story cards made on a Kindle. Nothing was uploaded anywhere.';
    return loadCovers(data).then(function (covers) { return renderCards(data, covers); });
  }).then(function () {
    if (!data) return;
    $('save').disabled = false;
    $('save').addEventListener('click', saveAll);
    setupActions();
  }).catch(fail);
})();

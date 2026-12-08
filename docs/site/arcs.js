/* Every link between verses, drawn at once.

   The links come from arcs.bin.gz, which sits beside this file on the same
   site. It holds the 216,365 cross-references of the app: a gzip of "GBA1", the
   length of a JSON header, the header (books, chapters, counts) and then three
   lists, one number for each link: where it starts and ends on the line from
   Genesis to Revelation (one place for each verse), and how well attested it is.

   The drawing is the same as the one in the app: each link is an arc over the
   line, longer links higher, and where arcs overlap they build up, so crowded
   places glow. */
(() => {
  "use strict";

  const BACKGROUND = [11, 19, 48];
  const TINTS = [[230, 189, 98], [114, 174, 255], [255, 143, 168], [95, 220, 174]];
  const KINDS = [
    "Old Testament to Old Testament",
    "New Testament to New Testament",
    "Old Testament to New Testament",
    "Apocrypha, either end",
  ];
  const HEIGHT = 0.33; // of the width

  /* How the books fall into the usual groups, for the labels under the line. */
  const GROUPS = [
    ["Law", "GEN", "DEU"], ["History", "JOS", "EST"], ["Poetry", "JOB", "SNG"],
    ["Prophets", "ISA", "MAL"], ["Gospels and Acts", "MAT", "ACT"],
    ["Letters", "ROM", "JUD"], ["Rev.", "REV", "REV"],
  ];

  const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const number = (n) => n.toLocaleString("en-US");
  const make = (tag, props = {}, ...children) => {
    const node = Object.assign(document.createElement(tag), props);
    node.append(...children);
    return node;
  };

  /* ---------- reading the file ---------- */

  /* A small inflate, for browsers that cannot unzip by themselves. */
  const inflate = (() => {
    const LBASE = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
    const LEXT = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
    const DBASE = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577];
    const DEXT = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
    const ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

    const table = (lengths) => {
      const count = new Uint16Array(16), offs = new Uint16Array(16);
      const symbol = new Uint16Array(lengths.length);
      for (const l of lengths) count[l]++;
      for (let l = 1; l < 15; l++) offs[l + 1] = offs[l] + count[l];
      lengths.forEach((l, s) => { if (l) symbol[offs[l]++] = s; });
      return { count, symbol };
    };
    const fixed = (() => {
      const l = new Uint8Array(288);
      l.fill(8, 0, 144); l.fill(9, 144, 256); l.fill(7, 256, 280); l.fill(8, 280, 288);
      return [table(l), table(new Uint8Array(30).fill(5))];
    })();

    return (src, start, size) => {
      const out = new Uint8Array(size);
      let pos = start, o = 0, buffer = 0, held = 0;
      const bits = (need) => {
        let value = buffer;
        while (held < need) { value |= src[pos++] << held; held += 8; }
        buffer = value >> need;
        held -= need;
        return value & ((1 << need) - 1);
      };
      const decode = (h) => {
        let code = 0, first = 0, index = 0;
        for (let len = 1; len <= 15; len++) {
          code |= bits(1);
          const count = h.count[len];
          if (code - count < first) return h.symbol[index + (code - first)];
          index += count; first += count; first <<= 1; code <<= 1;
        }
        throw new Error("Bad data");
      };
      const codes = (lit, dist) => {
        for (;;) {
          let sym = decode(lit);
          if (sym < 256) { out[o++] = sym; continue; }
          if (sym === 256) return;
          sym -= 257;
          const len = LBASE[sym] + bits(LEXT[sym]);
          const d = decode(dist);
          const back = DBASE[d] + bits(DEXT[d]);
          for (let k = 0; k < len; k++, o++) out[o] = out[o - back];
        }
      };
      let last;
      do {
        last = bits(1);
        const type = bits(2);
        if (type === 0) {
          buffer = 0; held = 0;
          const len = src[pos] | (src[pos + 1] << 8);
          pos += 4;
          out.set(src.subarray(pos, pos + len), o);
          o += len; pos += len;
        } else if (type === 1) {
          codes(fixed[0], fixed[1]);
        } else {
          const nlen = bits(5) + 257, ndist = bits(5) + 1, ncode = bits(4) + 4;
          const lengths = new Uint8Array(320);
          for (let i = 0; i < ncode; i++) lengths[ORDER[i]] = bits(3);
          const header = table(lengths.subarray(0, 19));
          let i = 0;
          const all = new Uint8Array(nlen + ndist);
          while (i < nlen + ndist) {
            const sym = decode(header);
            if (sym < 16) { all[i++] = sym; continue; }
            let repeat, value = 0;
            if (sym === 16) { value = all[i - 1]; repeat = 3 + bits(2); }
            else if (sym === 17) repeat = 3 + bits(3);
            else repeat = 11 + bits(7);
            while (repeat--) all[i++] = value;
          }
          codes(table(all.subarray(0, nlen)), table(all.subarray(nlen)));
        }
      } while (!last);
      return out;
    };
  })();

  const gunzip = async (bytes) => {
    if (bytes[0] !== 0x1f || bytes[1] !== 0x8b) return bytes; // already unzipped
    if ("DecompressionStream" in window) {
      try {
        const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"));
        return new Uint8Array(await new Response(stream).arrayBuffer());
      } catch (e) { /* use the small inflate below */ }
    }
    const flags = bytes[3];
    let at = 10;
    if (flags & 4) at += 2 + (bytes[at] | (bytes[at + 1] << 8));
    if (flags & 8) while (bytes[at++]);
    if (flags & 16) while (bytes[at++]);
    if (flags & 2) at += 2;
    const n = bytes.length;
    const size = (bytes[n - 4] | (bytes[n - 3] << 8) | (bytes[n - 2] << 16) | (bytes[n - 1] << 24)) >>> 0;
    return inflate(bytes, at, size);
  };

  const parse = (bytes) => {
    const text = new TextDecoder();
    if (text.decode(bytes.subarray(0, 4)) !== "GBA1") throw new Error("Not a link file");
    const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
    const headerLength = view.getUint32(4, true);
    const header = JSON.parse(text.decode(bytes.subarray(8, 8 + headerLength)));
    const n = header.links, at = 8 + headerLength;
    /* slice() copies, which also lines the numbers up for the typed arrays. */
    const from = new Uint16Array(bytes.slice(at, at + 2 * n).buffer);
    const to = new Uint16Array(bytes.slice(at + 2 * n, at + 4 * n).buffer);
    const weight = bytes.slice(at + 4 * n, at + 5 * n);
    const books = header.books.map(([code, name, section, start, count, chapters]) =>
      ({ code, name, section, start, count, end: start + count, chapters }));
    const verses = header.verses;
    const bookOf = new Uint8Array(verses), chapterOf = new Uint16Array(verses);
    const chapters = [];
    books.forEach((book, b) => {
      let place = book.start;
      book.chapters.forEach((size, c) => {
        chapters.push({ book: b, number: c + 1, start: place, end: place + size });
        chapterOf.fill(chapters.length - 1, place, place + size);
        place += size;
      });
      bookOf.fill(b, book.start, book.end);
      book.first = chapters.length - book.chapters.length;
    });
    const side = (p) => (books[bookOf[p]].section === "Old Testament" ? 0 : books[bookOf[p]].section === "New Testament" ? 1 : 2);
    const kinds = new Uint8Array(n), kindCounts = [0, 0, 0, 0];
    for (let i = 0; i < n; i++) {
      const a = side(from[i]), b = side(to[i]);
      kinds[i] = a === 2 || b === 2 ? 3 : a !== b ? 2 : a;
      kindCounts[kinds[i]]++;
    }
    return { books, chapters, verses, from, to, weight, kinds, kindCounts, bookOf, chapterOf, links: n };
  };

  /* ---------- drawing ---------- */

  /* Draws the arcs and returns the pixels. It runs in a worker when it can,
     so it is written to stand alone. [lo, hi) is the part of the line to bring
     forward, or -1; [mask] says which kinds of link to draw. */
  const render = (D, p) => {
    const W = p.w, H = p.h, base = H - 4, scale = W / D.verses, n = D.from.length;
    const density = [0, 1, 2, 3].map((k) => ((p.mask >> k) & 1 ? new Uint32Array(W * H) : null));
    const lo = p.lo, hi = p.hi, STEP = 1.3;
    for (let i = 0; i < n; i++) {
      const kind = D.kinds[i];
      const cells = density[kind];
      if (!cells) continue;
      const a = D.from[i], b = D.to[i];
      let w = D.weight[i];
      if (lo >= 0 && !((a >= lo && a < hi) || (b >= lo && b < hi))) w = (w >> p.dim) + 1;
      const xa = (a + 0.5) * scale, r = ((b + 0.5) * scale - xa) / 2;
      if (r < 0.75) { cells[(base - 1) * W + (xa | 0)] += w; continue; }
      const centre = xa + r, high = r * 0.6, turn = STEP / r;
      const cd = Math.cos(turn), sd = Math.sin(turn);
      let c = -1, s = 0;
      const steps = Math.ceil(Math.PI / turn);
      for (let k = 0; k <= steps; k++) {
        cells[(base - ((high * s) | 0)) * W + ((centre + r * c) | 0)] += w;
        const next = c * cd + s * sd;
        s = s * cd - c * sd;
        c = next;
      }
    }
    const total = new Uint32Array(W * H), sample = [];
    for (let q = 0; q < W * H; q++) {
      let sum = 0;
      for (let k = 0; k < 4; k++) if (density[k]) sum += density[k][q];
      total[q] = sum;
      if (sum > 0 && q % 5 === 0) sample.push(sum);
    }
    sample.sort((x, y) => x - y);
    const top = sample.length ? sample[Math.floor(sample.length * 0.985)] + 1 : 1;
    const back = p.back, tint = p.tint;
    const pixels = new Uint8ClampedArray(W * H * 4);
    for (let q = 0; q < W * H; q++) {
      const sum = total[q], o = q * 4;
      pixels[o + 3] = 255;
      if (sum === 0) { pixels[o] = back[0]; pixels[o + 1] = back[1]; pixels[o + 2] = back[2]; continue; }
      const level = Math.min(1, Math.pow(sum / top, 0.5)) * 0.97 + 0.03;
      let red = 0, green = 0, blue = 0;
      for (let k = 0; k < 4; k++) {
        if (!density[k]) continue;
        const share = density[k][q] / sum;
        red += tint[k][0] * share; green += tint[k][1] * share; blue += tint[k][2] * share;
      }
      pixels[o] = back[0] + (red - back[0]) * level;
      pixels[o + 1] = back[1] + (green - back[1]) * level;
      pixels[o + 2] = back[2] + (blue - back[2]) * level;
    }
    return pixels;
  };

  /* One worker for the page, made from the code above. */
  let worker = null, workerBroken = false, waiting = null, job = 0;
  const startWorker = (data) => {
    if (worker || workerBroken || typeof Worker === "undefined") return;
    try {
      const code = `let D=null;const render=${render.toString()};
        onmessage=(e)=>{const m=e.data;if(m.data){D=m.data;return;}
        const px=render(D,m);postMessage({id:m.id,w:m.w,h:m.h,px},[px.buffer]);};`;
      worker = new Worker(URL.createObjectURL(new Blob([code], { type: "text/javascript" })));
      worker.onmessage = (e) => { if (waiting && waiting.id === e.data.id) waiting.done(e.data); };
      worker.onerror = () => { workerBroken = true; worker = null; if (waiting) waiting.fail(); };
      worker.postMessage({ data: { verses: data.verses, from: data.from, to: data.to, weight: data.weight, kinds: data.kinds } });
    } catch (e) { workerBroken = true; worker = null; }
  };

  const paint = (data, params) => new Promise((resolve) => {
    const id = ++job;
    const message = { ...params, id, back: BACKGROUND, tint: TINTS };
    const local = () => setTimeout(() => resolve({ id, w: params.w, h: params.h, px: render(data, message) }), 20);
    startWorker(data);
    if (!worker) return local();
    waiting = { id, done: resolve, fail: local };
    worker.postMessage(message);
  }).then((result) => (result.id === job ? result : null));

  /* ---------- the picture on the page ---------- */

  const mount = (root) => {
    const full = root.dataset.mode === "full";
    const stage = root.querySelector(".arcs-stage");
    const canvas = root.querySelector(".arcs-canvas");
    const poster = root.querySelector(".arcs-poster");
    const strip = root.querySelector(".arcs-strip");
    const groups = root.querySelector(".arcs-groups");
    const key = root.querySelector(".arcs-key");
    const status = root.querySelector(".arcs-status");
    const panel = root.querySelector(".arcs-panel");
    const select = root.querySelector(".arcs-book");
    const tip = root.querySelector(".arcs-tip");
    const g = canvas.getContext("2d");

    let data = null, book = -1, chapter = -1, mask = 15, shownWidth = 0, drawing = 0;
    let blocks = [];

    const said = (text) => { status.textContent = text; };

    /* ----- what is chosen ----- */
    const range = () => {
      if (chapter >= 0) return [data.chapters[chapter].start, data.chapters[chapter].end];
      if (book >= 0) return [data.books[book].start, data.books[book].end];
      return [-1, -1];
    };
    const nameOf = (c) => `${data.books[data.chapters[c].book].name} ${data.chapters[c].number}`;

    /* Counts the links that touch [lo, hi), by what is at the other end. */
    const reach = (lo, hi) => {
      const byBook = new Uint32Array(data.books.length), byChapter = new Uint32Array(data.chapters.length);
      let total = 0;
      for (let i = 0; i < data.links; i++) {
        const a = data.from[i], b = data.to[i];
        const inA = a >= lo && a < hi, inB = b >= lo && b < hi;
        if (!inA && !inB) continue;
        const other = inA ? b : a;
        total++;
        byBook[data.bookOf[other]]++;
        byChapter[data.chapterOf[other]]++;
      }
      return { total, byBook, byChapter };
    };
    /* How many links touch each chapter (a link inside one chapter counts once). */
    let touching = null;
    const touches = () => {
      if (touching) return touching;
      touching = new Uint32Array(data.chapters.length);
      for (let i = 0; i < data.links; i++) {
        const a = data.chapterOf[data.from[i]], b = data.chapterOf[data.to[i]];
        touching[a]++;
        if (b !== a) touching[b]++;
      }
      return touching;
    };
    const ranked = (counts, keep = 6) =>
      Array.from(counts, (n, i) => [i, n]).filter(([, n]) => n > 0).sort((x, y) => y[1] - x[1] || x[0] - y[0]).slice(0, keep);

    const bars = (rows, label, pick) => {
      const biggest = rows.length ? rows[0][1] : 1;
      const list = make("ol", { className: "arcs-rows" });
      rows.forEach(([index, count]) => {
        const row = make("li");
        const button = make("button", { type: "button", className: "arcs-row" },
          make("span", { textContent: label(index) }), make("b", { textContent: number(count) }));
        button.style.setProperty("--share", `${Math.max(4, (count / biggest) * 100)}%`);
        button.addEventListener("click", () => pick(index));
        row.append(button);
        list.append(row);
      });
      return list;
    };

    /* ----- the panel under the picture ----- */
    const describe = () => {
      panel.replaceChildren();
      if (book < 0) {
        const lead = make("p", { className: "arcs-lead" },
          full ? "Touch a book on the line, or choose one from the list, to bring its links forward."
            : "Touch a book on the line to bring its links forward.");
        panel.append(lead);
        if (full) {
          const busy = ranked(touches(), 10);
          panel.append(
            make("h3", { textContent: "The most linked chapters" }),
            make("p", { className: "arcs-note", textContent: "Counted by the links that start or end in them." }),
            bars(busy, nameOf, (c) => choose(data.chapters[c].book, c))
          );
        }
        return;
      }
      const b = data.books[book];
      if (chapter < 0) {
        const r = reach(b.start, b.end);
        panel.append(
          make("h3", { textContent: b.name }),
          make("p", { className: "arcs-lead", textContent: `${number(r.total)} links start or end in ${b.name}. Most of them are with:` }),
          bars(ranked(r.byBook, 6), (i) => (i === book ? `${b.name} itself` : data.books[i].name), (i) => choose(i))
        );
        if (full) {
          const own = touches();
          const heat = make("div", { className: "arcs-chapters" });
          heat.setAttribute("role", "group");
          heat.setAttribute("aria-label", `Chapters of ${b.name}`);
          let top = 1;
          for (let c = 0; c < b.chapters.length; c++) top = Math.max(top, own[b.first + c]);
          b.chapters.forEach((_, c) => {
            const count = own[b.first + c];
            const chip = make("button", { type: "button", textContent: String(c + 1), title: `${b.name} ${c + 1}: ${number(count)} links` });
            const heatOf = Math.sqrt(count / top);
            chip.style.setProperty("--heat", heatOf.toFixed(2));
            if (heatOf > 0.55) chip.dataset.hot = "";
            chip.addEventListener("click", () => choose(book, b.first + c));
            heat.append(chip);
          });
          panel.append(
            make("h4", { textContent: "Chapter by chapter" }),
            make("p", { className: "arcs-note", textContent: "Brighter chapters have more links. Choose one to see where it leads." }),
            heat
          );
        } else {
          panel.append(make("p", { className: "arcs-note" },
            make("a", { href: `connections.html#${b.code}`, textContent: `Go through ${b.name} chapter by chapter` })));
        }
      } else {
        const c = data.chapters[chapter];
        const r = reach(c.start, c.end);
        panel.append(
          make("h3", { textContent: nameOf(chapter) }),
          make("p", { className: "arcs-lead", textContent: `${number(r.total)} links start or end in this chapter. It leads most often to:` }),
          bars(ranked(r.byChapter, 12).filter(([i]) => i !== chapter), nameOf, (i) => choose(data.chapters[i].book, i)),
          make("p", { className: "arcs-note" },
            make("button", { type: "button", className: "link", textContent: `Back to all of ${b.name}`, onclick: () => choose(book) }))
        );
      }
      panel.append(make("p", { className: "arcs-clear" },
        make("button", { type: "button", className: "btn quiet small", textContent: "Show everything", onclick: () => choose(-1) })));
    };

    const strokes = () => {
      blocks.forEach((node, i) => node.classList.toggle("chosen", i === book));
      select.value = String(book);
      if (full) {
        const code = book < 0 ? "" : data.books[book].code + (chapter >= 0 ? `-${data.chapters[chapter].number}` : "");
        history.replaceState(null, "", code ? `#${code}` : location.pathname + location.search);
      }
    };

    const choose = (b, c = -1) => {
      book = b;
      chapter = c;
      strokes();
      describe();
      draw();
      if (b < 0) said(`All ${number(data.links)} links.`);
      else if (c >= 0) said(`${nameOf(c)} brought forward.`);
      else said(`${data.books[b].name} brought forward.`);
    };

    /* ----- drawing on the canvas ----- */
    const draw = async () => {
      const ratio = Math.min(devicePixelRatio || 1, 2);
      const w = Math.min(2600, Math.round(stage.clientWidth * ratio));
      const h = Math.round(w * HEIGHT);
      if (!w) return;
      const [lo, hi] = range();
      const mine = ++drawing;
      root.setAttribute("aria-busy", "true");
      /* A quick run of touches draws once, for the last of them. */
      await new Promise((resolve) => setTimeout(resolve, 40));
      if (mine !== drawing) return;
      const result = await paint(data, { w, h, lo, hi, mask, dim: chapter >= 0 ? 5 : 3 });
      if (!result || mine !== drawing) return;
      root.removeAttribute("aria-busy");
      canvas.width = result.w;
      canvas.height = result.h;
      g.putImageData(new ImageData(result.px, result.w, result.h), 0, 0);
      if (canvas.hidden) {
        canvas.hidden = false;
        if (!still) canvas.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 500, easing: "ease-out" });
        if (poster) poster.hidden = true;
      }
      shownWidth = stage.clientWidth;
    };

    /* ----- the books along the line ----- */
    const place = () => {
      const width = stage.clientWidth;
      blocks.forEach((node, i) => {
        const b = data.books[i];
        const room = (b.count / data.verses) * width;
        node.textContent = room > b.name.length * 6.6 + 8 ? b.name : room > 26 ? b.code : "";
      });
    };
    const buildLine = () => {
      strip.replaceChildren();
      blocks = data.books.map((b, i) => {
        const node = make("i", { className: b.section === "Old Testament" ? "old" : "new" });
        node.style.left = `${(b.start / data.verses) * 100}%`;
        node.style.width = `${(b.count / data.verses) * 100}%`;
        node.dataset.code = b.code;
        strip.append(node);
        return node;
      });
      groups.replaceChildren();
      const index = (code) => data.books.findIndex((b) => b.code === code);
      GROUPS.forEach(([name, first, last]) => {
        const a = data.books[index(first)], z = data.books[index(last)];
        const span = make("span", { textContent: name });
        const wide = ((z.end - a.start) / data.verses) * 100;
        /* A group too narrow for its name hangs it from the end of the line. */
        if (wide < 4) { span.style.right = "0"; span.style.overflow = "visible"; }
        else { span.style.left = `${(a.start / data.verses) * 100}%`; span.style.width = `${wide}%`; }
        groups.append(span);
      });
      select.replaceChildren(make("option", { value: "-1", textContent: "The whole Bible" }),
        ...data.books.map((b, i) => make("option", { value: String(i), textContent: b.name })));
      select.disabled = false;
      place();
    };

    const buildKey = () => {
      key.replaceChildren();
      KINDS.forEach((title, k) => {
        if (!data.kindCounts[k]) return;
        const dot = make("i");
        dot.style.background = `rgb(${TINTS[k].join(",")})`;
        const button = make("button", { type: "button", className: "arcs-kind" }, dot,
          make("span", { textContent: title }), make("b", { textContent: number(data.kindCounts[k]) }));
        button.setAttribute("aria-pressed", "true");
        button.dataset.kind = String(k);
        button.addEventListener("click", () => {
          mask ^= 1 << k;
          if (!(mask & 7) && !(mask & 8)) mask = 15;
          key.querySelectorAll(".arcs-kind").forEach((b) => b.setAttribute("aria-pressed", String(Boolean((mask >> b.dataset.kind) & 1))));
          draw();
        });
        key.append(button);
      });
    };

    /* ----- touching the picture ----- */
    const placeAt = (event) => {
      const box = stage.getBoundingClientRect();
      const x = Math.min(Math.max((event.clientX - box.left) / box.width, 0), 0.99999);
      return { place: Math.floor(x * data.verses), x: event.clientX - box.left };
    };
    stage.addEventListener("pointermove", (event) => {
      if (!data || event.pointerType !== "mouse") return;
      const { place: p, x } = placeAt(event);
      const b = data.bookOf[p];
      blocks.forEach((node, i) => node.classList.toggle("near", i === b));
      tip.textContent = full ? nameOf(data.chapterOf[p]) : data.books[b].name;
      tip.style.left = `${x}px`;
      tip.hidden = false;
    });
    stage.addEventListener("pointerleave", () => {
      tip.hidden = true;
      blocks.forEach((node) => node.classList.remove("near"));
    });
    stage.addEventListener("click", (event) => {
      if (!data) return;
      const { place: p } = placeAt(event);
      const b = data.bookOf[p];
      if (full && b === book) {
        const c = data.chapterOf[p];
        choose(b, c === chapter ? -1 : c);
      } else {
        choose(b === book && !full ? -1 : b);
      }
    });
    select.addEventListener("change", () => choose(Number(select.value)));

    /* ----- starting ----- */
    const load = async () => {
      try {
        said(`Drawing ${root.dataset.count || "all"} links…`);
        const response = await fetch(root.dataset.src);
        if (!response.ok) throw new Error(String(response.status));
        data = parse(await gunzip(new Uint8Array(await response.arrayBuffer())));
        buildLine();
        buildKey();
        const start = (location.hash || "").replace("#", "").match(/^([0-9A-Z]{3})(?:-(\d+))?$/);
        let b = -1, c = -1;
        if (full && start) {
          b = data.books.findIndex((x) => x.code === start[1]);
          if (b >= 0 && start[2] && +start[2] <= data.books[b].chapters.length) c = data.books[b].first + (+start[2] - 1);
        }
        book = b; chapter = c;
        strokes();
        describe();
        await draw();
        said(`All ${number(data.links)} links, drawn at once.`);
        if (b >= 0) said(c >= 0 ? `${nameOf(c)} brought forward.` : `${data.books[b].name} brought forward.`);
      } catch (e) {
        said("The links could not be drawn here. The picture above is a still copy.");
        root.removeAttribute("aria-busy");
      }
    };
    let timer = 0;
    addEventListener("resize", () => {
      clearTimeout(timer);
      timer = setTimeout(() => {
        if (!data || stage.clientWidth === shownWidth) return;
        place();
        draw();
      }, 250);
    });
    if (root.dataset.eager !== undefined) load();
    else {
      new IntersectionObserver((entries, observer) => {
        if (entries.some((e) => e.isIntersecting)) { observer.disconnect(); load(); }
      }, { rootMargin: "500px 0px" }).observe(root);
    }
  };

  document.querySelectorAll("[data-arcs]").forEach(mount);
  window.GeckoArcs = { parse, gunzip, render };
})();

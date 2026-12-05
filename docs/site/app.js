/* The moving parts of the page. Everything shown comes from data.js, which is
   gathered from the app's own databases. */
(() => {
  "use strict";

  const still = matchMedia("(prefers-reduced-motion: reduce)").matches;
  const $ = (id) => document.getElementById(id);
  const make = (tag, props = {}, ...children) => {
    const node = Object.assign(document.createElement(tag), props);
    node.append(...children);
    return node;
  };

  /* Runs [enter] and [leave] as a part of the page comes and goes. */
  const watch = (node, enter, leave, threshold = 0.25) => {
    new IntersectionObserver(
      (entries) => entries.forEach((e) => (e.isIntersecting ? enter() : leave && leave())),
      { threshold }
    ).observe(node);
  };

  /* ---------- top bar ---------- */
  const top = document.querySelector(".top");
  const solid = () => top.classList.toggle("solid", scrollY > 24);
  addEventListener("scroll", solid, { passive: true });
  solid();

  /* ---------- the headline, a word at a time ---------- */
  document.querySelectorAll("[data-rise]").forEach((node) => {
    const words = node.textContent.trim().split(/\s+/);
    node.setAttribute("aria-label", words.join(" "));
    node.textContent = "";
    words.forEach((word, i) => {
      const span = make("span", { className: "word", textContent: word });
      span.style.animationDelay = `${0.15 + i * 0.09}s`;
      span.setAttribute("aria-hidden", "true");
      node.append(span, " ");
    });
  });

  /* ---------- embers from the cover ---------- */
  (() => {
    const canvas = $("embers");
    if (still) return;
    const g = canvas.getContext("2d");
    let width = 0, height = 0, running = false, last = 0;
    const embers = [];
    const spark = () => {
      const x = Math.random();
      return {
        x, y: 1 + Math.random() * 0.1,
        rise: 0.03 + Math.random() * 0.09,
        sway: Math.random() * 6.28,
        size: 0.6 + Math.random() * 2.2,
        life: 0, span: 5 + Math.random() * 8,
        hot: Math.random() < 0.55,
      };
    };
    const size = () => {
      const ratio = Math.min(devicePixelRatio || 1, 2);
      width = canvas.clientWidth;
      height = canvas.clientHeight;
      canvas.width = width * ratio;
      canvas.height = height * ratio;
      g.setTransform(ratio, 0, 0, ratio, 0, 0);
    };
    const draw = (now) => {
      if (!running) return;
      const dt = Math.min((now - last) / 1000, 0.05);
      last = now;
      g.clearRect(0, 0, width, height);
      g.globalCompositeOperation = "lighter";
      for (let i = 0; i < embers.length; i++) {
        const e = embers[i];
        e.life += dt;
        e.y -= e.rise * dt;
        const t = e.life / e.span;
        if (t >= 1 || e.y < -0.05) { embers[i] = spark(); continue; }
        const x = e.x * width + Math.sin(e.sway + e.life * 1.3) * 16;
        const y = e.y * height;
        const glow = Math.sin(Math.PI * t) * (0.7 + 0.3 * Math.sin(e.life * 9 + e.sway));
        const colour = e.hot ? "238,138,61" : "255,208,120";
        g.fillStyle = `rgba(${colour},${glow * 0.16})`;
        g.beginPath(); g.arc(x, y, e.size * 3.6, 0, 6.29); g.fill();
        g.fillStyle = `rgba(${colour},${glow * 0.9})`;
        g.beginPath(); g.arc(x, y, e.size * 0.8, 0, 6.29); g.fill();
      }
      requestAnimationFrame(draw);
    };
    size();
    addEventListener("resize", size);
    for (let i = 0; i < 70; i++) {
      const e = spark();
      e.y = Math.random();
      e.life = Math.random() * e.span;
      embers.push(e);
    }
    watch(canvas, () => {
      if (running) return;
      running = true;
      last = performance.now();
      requestAnimationFrame(draw);
    }, () => { running = false; }, 0);
  })();

  /* Splits text into words and letters so that each can be lit. */
  const letters = (node, text) => {
    const spans = [];
    text.split(/( )/).forEach((part) => {
      if (part === " ") {
        spans.push(null);
        node.append(" ");
      } else if (part) {
        const word = make("span", { className: "w" });
        for (const letter of part) {
          const span = make("span", { className: "c", textContent: letter });
          spans.push(span);
          word.append(span);
        }
        node.append(word);
      }
    });
    node.setAttribute("aria-label", text);
    return spans;
  };

  /* ---------- listening: Psalm 23 ---------- */
  const audio = new Audio("site/audio/psalm23.mp3");
  audio.preload = "metadata";
  const sample = new Audio();

  (() => {
    const box = $("lyrics");
    const play = $("play");
    const progress = $("progress");
    const track = make("div", { className: "track" });
    box.append(track);
    const lines = DATA.psalm.map((verse) => {
      const node = make("p", { className: "line" });
      const spans = letters(node, verse.text);
      track.append(node);
      return { node, spans, t: verse.t, e: verse.e, said: -1 };
    });
    const first = lines[0].t[0] - 60;
    const end = lines[lines.length - 1].e + 120;
    let here = -1, seen = false, demoFrom = 0, frame = 0;

    const show = (index) => {
      if (index === here) return;
      here = index;
      lines.forEach((line, i) => {
        line.node.classList.toggle("here", i === index);
        line.node.classList.toggle("near", Math.abs(i - index) === 1);
      });
      const node = lines[index].node;
      track.style.transform = `translateY(${-(node.offsetTop - 120 - (box.clientHeight - 240) * 0.16)}px)`;
    };

    /* [at] is in hundredths of a second from the start of the sound. */
    const light = (at) => {
      let index = 0;
      lines.forEach((line, i) => { if (at >= line.t[0]) index = i; });
      show(index);
      lines.forEach((line) => {
        let reached = -1;
        if (at >= line.e) reached = line.spans.length;
        else if (at >= line.t[0]) {
          while (reached + 1 < line.t.length && line.t[reached + 1] <= at) reached++;
        }
        if (reached === line.said) return;
        line.said = reached;
        line.spans.forEach((span, c) => {
          if (!span) return;
          span.classList.toggle("said", c < reached);
          span.classList.toggle("now", c === reached);
        });
      });
    };

    /* Plays with sound when asked; until then shows the lighting silently. */
    const tick = (now) => {
      if (!audio.paused) {
        light(audio.currentTime * 100);
        progress.style.transform = `scaleX(${audio.currentTime / (audio.duration || 1)})`;
      } else if (seen && !still && audio.currentTime === 0) {
        if (!demoFrom) demoFrom = now;
        const at = first + (now - demoFrom) / 10;
        if (at > end) demoFrom = now;
        light(at);
      } else {
        frame = 0;
        return;
      }
      frame = requestAnimationFrame(tick);
    };
    const run = () => { if (!frame) frame = requestAnimationFrame(tick); };

    const state = () => {
      const on = !audio.paused;
      play.classList.toggle("on", on);
      play.setAttribute("aria-label", on ? "Pause" : "Play Psalm 23");
    };
    const toggle = () => {
      if (audio.paused) {
        sample.pause();
        audio.play().then(run, () => {});
      } else {
        audio.pause();
      }
    };
    play.addEventListener("click", toggle);
    audio.addEventListener("play", () => { state(); run(); });
    audio.addEventListener("pause", state);
    audio.addEventListener("ended", () => {
      audio.currentTime = 0;
      demoFrom = 0;
      progress.style.transform = "scaleX(0)";
      state();
      run();
    });
    $("hear").addEventListener("click", () => {
      $("listen").scrollIntoView();
      if (audio.paused) toggle();
    });
    watch(box, () => { seen = true; demoFrom = 0; run(); }, () => { seen = false; });
    show(0);
    if (still) lines.forEach((line) => line.spans.forEach((s) => s && s.classList.add("said")));
  })();

  /* ---------- the voices ---------- */
  (() => {
    const buttons = [...document.querySelectorAll("[data-sample]")];
    let playing = "";
    const mark = () => buttons.forEach((b) => {
      b.setAttribute("aria-pressed", String(!sample.paused && b.dataset.sample === playing));
    });
    buttons.forEach((button) => button.addEventListener("click", () => {
      const name = button.dataset.sample;
      if (name === playing && !sample.paused) {
        sample.pause();
        return;
      }
      audio.pause();
      playing = name;
      sample.src = `site/audio/${name}.mp3`;
      sample.play().catch(() => {});
    }));
    ["play", "pause", "ended"].forEach((e) => sample.addEventListener(e, mark));
    mark();
  })();

  /* ---------- the letter, inked as it is read ---------- */
  (() => {
    if (still) return;
    const words = [];
    $("letter").querySelectorAll("p:not(.sign)").forEach((p) => {
      const text = p.textContent.trim().split(/\s+/);
      p.textContent = "";
      text.forEach((word, i) => {
        // The first word keeps its drop capital, so it is not wrapped.
        if (i === 0 && p.classList.contains("first")) {
          p.append(word, " ");
          return;
        }
        const span = make("span", { className: "ink", textContent: word });
        words.push(span);
        p.append(span, " ");
      });
    });
    const ink = () => {
      const line = innerHeight * 0.78;
      words.forEach((word) => word.classList.toggle("dry", word.getBoundingClientRect().top < line));
    };
    addEventListener("scroll", ink, { passive: true });
    addEventListener("resize", ink);
    ink();
  })();

  /* ---------- the shelf of books ---------- */
  (() => {
    const canons = [["", "All"], ["J", "Jewish"], ["P", "Protestant"], ["C", "Catholic"], ["O", "Orthodox"], ["E", "Ethiopian"]];
    /* The app's shelves, gathered into a few colours. */
    const groups = [
      ["Old Testament", "#d9a441", ["Old Testament"]],
      ["Apocrypha", "#e0703a", ["Apocrypha"]],
      ["New Testament", "#f1ead6", ["New Testament"]],
      ["Enoch and Jubilees", "#7fae56", ["Other writings"]],
      ["Apostolic Fathers", "#6fb3c4", ["Apostolic Fathers"]],
      ["Other gospel writings", "#d4707a", ["Sayings & Gnostic", "Infancy & Mary", "Passion & Pilate", "Fragment Gospels"]],
      ["Acts, letters and apocalypses", "#7d8fd6", ["Acts", "Letters", "Apocalypses"]],
      ["Psalms and oracles", "#a784c9", ["Psalms & Odes", "Sibylline Oracles"]],
    ];
    const colour = new Map(groups.flatMap(([, c, sections]) => sections.map((s) => [s, c])));
    const shelf = $("shelf");
    const card = $("bookcard");
    const count = $("count");
    const biggest = Math.max(...DATA.shelf.map((b) => b[5]));
    let canon = "";

    const spines = DATA.shelf.map((book, i) => {
      const [name, section, held, date, intro, size] = book;
      const spine = make("button", { type: "button", className: "spine", title: name });
      spine.setAttribute("aria-label", name);
      spine.style.setProperty("--c", colour.get(section) || "#8f9ab8");
      /* Longer books stand taller. */
      spine.style.height = `${Math.round(22 + 42 * (size / biggest) ** 0.34)}px`;
      spine.style.transitionDelay = still ? "0s" : `${i * 4}ms`;
      spine.addEventListener("click", () => pick(i));
      shelf.append(spine);
      return spine;
    });

    const pick = (i) => {
      const [name, section, held, date, intro] = DATA.shelf[i];
      spines.forEach((s, n) => {
        s.style.transitionDelay = "0s";
        s.classList.toggle("picked", n === i);
        s.setAttribute("aria-pressed", String(n === i));
      });
      const kept = canons.filter(([letter]) => letter && held.includes(letter)).map(([, title]) => title);
      card.replaceChildren(
        make("h3", { textContent: name }),
        make("p", { className: "meta", textContent: [section === "Other writings" ? "" : section, date].filter(Boolean).join(". ") }),
        make("p", { textContent: intro }),
        make("p", {
          className: "meta",
          textContent: kept.length ? `In the Bible of: ${kept.join(", ")}.` : "Not in any of these five traditions’ Bibles.",
        })
      );
    };

    const choose = (letter, title) => {
      canon = letter;
      let lit = 0;
      spines.forEach((spine, i) => {
        const included = !canon || DATA.shelf[i][2].includes(canon);
        if (included) lit++;
        spine.style.transitionDelay = still ? "0s" : `${i * 3}ms`;
        spine.classList.toggle("out", !included);
      });
      count.textContent = canon ? `${lit} of ${DATA.shelf.length} are in the ${title} canon` : `${DATA.shelf.length} books`;
      [...$("canons").children].forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.canon === canon)));
    };

    canons.forEach(([letter, title]) => {
      const button = make("button", { type: "button", textContent: title });
      button.dataset.canon = letter;
      button.addEventListener("click", () => choose(letter, title));
      $("canons").append(button);
    });
    groups.forEach(([name, c]) => {
      const mark = make("i");
      mark.style.setProperty("--c", c);
      $("legend").append(make("span", {}, mark, name));
    });
    choose("", "All");
    pick(DATA.shelf.findIndex((b) => b[0] === "1 Enoch"));
    watch(shelf, () => shelf.classList.add("shown"), null, 0.05);
  })();

  /* ---------- words under a verse ---------- */
  (() => {
    const tokens = $("tokens");
    const entry = $("entry");
    const switches = [...document.querySelectorAll("[data-lang]")];
    let words = [], buttons = [], current = 0, timer = 0, lang = "hebrew", touched = false;

    const open = (i) => {
      current = i;
      const word = words[i];
      buttons.forEach((b, n) => b.setAttribute("aria-pressed", String(n === i)));
      const code = lang === "hebrew" ? "he" : "el";
      entry.classList.remove("swap");
      void entry.offsetWidth;
      entry.classList.add("swap");
      entry.replaceChildren(
        make("p", { className: "big", lang: code, dir: "auto", textContent: word.w }),
        make("p", { className: "say", textContent: `Say it ${word.say}` }),
        make("p", { textContent: word.is }),
        make("p", { className: "root" },
          "From ", make("span", { lang: code, dir: "auto", textContent: word.root }),
          `, “${word.rootIs}”, used ${word.uses.toLocaleString("en-US")} times.`)
      );
    };

    const load = (name) => {
      lang = name;
      const passage = DATA.original[name];
      words = passage.words;
      $("english").textContent = passage.english;
      $("reference").textContent = passage.ref;
      tokens.dir = name === "hebrew" ? "rtl" : "ltr";
      buttons = words.map((word, i) => {
        const button = make("button", { type: "button", textContent: word.w, lang: name === "hebrew" ? "he" : "el" });
        button.addEventListener("click", () => { touched = true; clearInterval(timer); open(i); });
        return button;
      });
      tokens.replaceChildren(...buttons);
      switches.forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.lang === name)));
      open(0);
    };

    switches.forEach((b) => b.addEventListener("click", () => load(b.dataset.lang)));
    load("hebrew");
    /* Walks along the verse until someone picks a word. */
    watch(tokens, () => {
      clearInterval(timer);
      if (!touched && !still) timer = setInterval(() => open((current + 1) % words.length), 2600);
    }, () => clearInterval(timer));
  })();

  /* ---------- cross-references ---------- */
  (() => {
    const canvas = $("arcs");
    const label = $("arclabel");
    const g = canvas.getContext("2d");
    const { arcs, books, chapters } = DATA.links;
    let width = 0, height = 0, drawn = 0, frame = 0, chosen = -1, shown = false;
    const base = () => height - 16;
    const x = (chapter) => 4 + ((chapter + 0.5) / chapters) * (width - 8);

    const colour = (span, alpha) => {
      const t = Math.min(1, span / (chapters * 0.75));
      const stops = [[255, 222, 148], [238, 138, 61], [125, 143, 214]];
      const [a, b, f] = t < 0.5 ? [stops[0], stops[1], t * 2] : [stops[1], stops[2], (t - 0.5) * 2];
      return `rgba(${a.map((v, i) => Math.round(v + (b[i] - v) * f)).join(",")},${alpha})`;
    };

    const axis = () => {
      books.forEach(([, start, count, testament], i) => {
        g.fillStyle = i === chosen ? "#ffffff" : testament ? "#f1ead6" : "#d9a441";
        g.globalAlpha = i === chosen || i % 2 ? 1 : 0.5;
        g.fillRect(x(start - 0.5), base() + 4, Math.max(1, x(start + count - 0.5) - x(start - 0.5) - 0.5), i === chosen ? 10 : 6);
      });
      g.globalAlpha = 1;
    };

    const arc = (i, alpha, line) => {
      const from = arcs[i * 2], to = arcs[i * 2 + 1];
      const a = x(from), b = x(to);
      const radius = (b - a) / 2;
      const tall = Math.min(radius, (base() - 6) * (0.18 + 0.82 * Math.sqrt((b - a) / width)));
      g.strokeStyle = colour(to - from, alpha);
      g.lineWidth = line;
      g.beginPath();
      g.ellipse(a + radius, base(), Math.max(radius, 0.1), Math.max(tall, 0.1), 0, Math.PI, 0);
      g.stroke();
    };

    const total = arcs.length / 2;
    const belongs = (i) => {
      if (chosen < 0) return true;
      const [, start, count] = books[chosen];
      return [arcs[i * 2], arcs[i * 2 + 1]].some((c) => c >= start && c < start + count);
    };

    const redraw = () => {
      g.clearRect(0, 0, width, height);
      for (let i = 0; i < drawn; i++) {
        if (chosen < 0) arc(i, 0.2, 0.8);
        else if (!belongs(i)) arc(i, 0.035, 0.6);
      }
      if (chosen >= 0) for (let i = 0; i < drawn; i++) if (belongs(i)) arc(i, 0.8, 1.1);
      axis();
    };

    const grow = () => {
      const next = Math.min(total, drawn + 14);
      for (let i = drawn; i < next; i++) arc(i, 0.2, 0.8);
      drawn = next;
      axis();
      frame = drawn < total ? requestAnimationFrame(grow) : 0;
    };

    const size = () => {
      const ratio = Math.min(devicePixelRatio || 1, 2);
      if (canvas.clientWidth === width) return;
      width = canvas.clientWidth;
      height = canvas.clientHeight;
      canvas.width = width * ratio;
      canvas.height = height * ratio;
      g.setTransform(ratio, 0, 0, ratio, 0, 0);
      redraw();
    };

    const point = (event) => {
      const box = canvas.getBoundingClientRect();
      const chapter = ((event.clientX - box.left - 4) / (width - 8)) * chapters;
      const found = books.findIndex(([, start, count]) => chapter >= start && chapter < start + count);
      if (found < 0 || found === chosen) return;
      chosen = found;
      cancelAnimationFrame(frame);
      frame = 0;
      drawn = total;
      redraw();
      const links = Array.from({ length: total }, (_, i) => i).filter(belongs).length;
      label.textContent = `${books[found][0]}: ${links} of these links`;
    };
    canvas.addEventListener("pointerdown", point);
    canvas.addEventListener("pointermove", point);
    canvas.addEventListener("pointerleave", (event) => {
      if (event.pointerType !== "mouse") return;
      chosen = -1;
      label.textContent = "Genesis to Revelation";
      redraw();
    });
    addEventListener("resize", size);
    size();
    axis();
    watch(canvas, () => {
      if (shown) return;
      shown = true;
      if (still) { drawn = total; redraw(); } else frame = requestAnimationFrame(grow);
    }, null, 0.4);
  })();

  /* ---------- the journey on the map ---------- */
  (() => {
    const svg = $("map");
    const NS = "http://www.w3.org/2000/svg";
    const el = (tag, attrs, parent = svg) => {
      const node = document.createElementNS(NS, tag);
      for (const [key, value] of Object.entries(attrs)) node.setAttribute(key, value);
      parent.append(node);
      return node;
    };
    const map = DATA.map;
    /* The part of the world the journey crosses. */
    const [west, south, east, north] = [29.2, 33.8, 38.6, 39.2];
    const squeeze = Math.cos((((south + north) / 2) * Math.PI) / 180);
    const px = (lon) => +((lon - west) * squeeze).toFixed(3);
    const py = (lat) => +(north - lat).toFixed(3);
    svg.setAttribute("viewBox", `0 0 ${px(east)} ${py(south)}`);

    const path = (line, close) => {
      let d = "";
      for (let i = 0; i < line.length; i += 2) d += `${i ? "L" : "M"}${px(line[i])} ${py(line[i + 1])}`;
      return close ? d + "Z" : d;
    };
    map.lake.forEach((line) => el("path", { d: path(line, true), class: "lake" }));
    map.river.forEach((line) => el("path", { d: path(line), class: "river" }));
    map.coast.forEach((line) => el("path", { d: path(line), class: "coast" }));

    const stops = map.places.map((p) => ({ ...p, x: px(p.lon), y: py(p.lat) }));
    el("path", { d: stops.map((s, i) => `${i ? "L" : "M"}${s.x} ${s.y}`).join(""), class: "trail" });
    const route = el("path", { d: "", class: "route" });
    /* Where each name sits beside its dot, so that near ones do not collide. */
    const beside = {
      Antioch: [0.18, 0.3, "start"],
      Seleucia: [-0.18, -0.1, "end"],
      Salamis: [0.14, -0.18, "start"],
      Paphos: [-0.14, 0.42, "end"],
      Perga: [-0.18, 0.08, "end"],
      "Pisidian Antioch": [0, -0.25, "middle"],
    };
    stops.forEach((s) => {
      s.ping = el("circle", { cx: s.x, cy: s.y, r: 0.18, class: "ping" });
      s.dot = el("circle", { cx: s.x, cy: s.y, r: 0.09, class: "dot" });
      const [dx, dy, anchor] = beside[s.name] || [0.15, 0, "start"];
      s.label = el("text", { x: s.x + dx, y: s.y + dy, "text-anchor": anchor });
      s.label.textContent = s.name;
    });

    let at = -1, timer = 0;
    const go = (i) => {
      at = i;
      stops.forEach((s, n) => {
        s.dot.classList.toggle("lit", n <= i);
        s.label.classList.toggle("lit", n <= i);
        s.ping.classList.toggle("on", n === i);
      });
      route.setAttribute("d", stops.slice(0, i + 1).map((s, n) => `${n ? "L" : "M"}${s.x} ${s.y}`).join(""));
      $("stop-name").textContent = stops[i].name;
      $("stop-ref").textContent = stops[i].verse;
      $("stop-text").textContent = stops[i].text;
    };
    stops.forEach((s, i) => s.dot.addEventListener("click", () => { clearInterval(timer); go(i); }));
    go(still ? stops.length - 1 : 0);
    watch(svg, () => {
      clearInterval(timer);
      if (!still) timer = setInterval(() => go((at + 1) % stops.length), 3600);
    }, () => clearInterval(timer));
  })();

  /* ---------- the guide ---------- */
  (() => {
    const chips = $("feelings");
    const answer = $("answer");
    let timers = [];

    const show = (i) => {
      const { feeling, ref, text } = DATA.guide[i];
      timers.forEach(clearTimeout);
      timers = [];
      answer.textContent = "";
      const spans = letters(answer, text).filter(Boolean);
      $("answer-ref").textContent = ref;
      spans.forEach((span, n) => {
        if (still) span.classList.add("said");
        else timers.push(setTimeout(() => span.classList.add("said"), 120 + n * 22));
      });
      [...chips.children].forEach((b, n) => b.setAttribute("aria-pressed", String(n === i)));
    };

    DATA.guide.forEach(({ feeling }, i) => {
      const button = make("button", { type: "button", textContent: feeling });
      button.addEventListener("click", () => show(i));
      chips.append(button);
    });
    let begun = false;
    watch(answer.parentElement, () => { if (!begun) { begun = true; show(0); } });
  })();

  /* ---------- screens that turn as they pass ---------- */
  (() => {
    const rail = $("rail");
    const screens = [...rail.children];
    /* How far the rail has to travel to put a screen in the middle. */
    const middleOf = (screen) => screen.offsetLeft - rail.offsetLeft + screen.offsetWidth / 2 - rail.clientWidth / 2;
    const step = (way) => rail.scrollBy({ left: way * (screens[1].offsetLeft - screens[0].offsetLeft), behavior: still ? "auto" : "smooth" });
    $("before").addEventListener("click", () => step(-1));
    $("after").addEventListener("click", () => step(1));
    /* A wide window starts part way along, so there are screens on both sides. */
    addEventListener("load", () => { if (rail.clientWidth > 900) rail.scrollLeft = middleOf(screens[2]); });
    if (still) return;
    let waiting = false;
    const turn = () => {
      waiting = false;
      const middle = rail.scrollLeft + rail.clientWidth / 2;
      screens.forEach((screen) => {
        const off = (screen.offsetLeft - rail.offsetLeft + screen.offsetWidth / 2 - middle) / screen.offsetWidth;
        const t = Math.max(-1.6, Math.min(1.6, off));
        screen.style.transform = `rotateY(${t * -16}deg) scale(${1 - Math.abs(t) * 0.08})`;
        screen.style.opacity = String(1 - Math.min(0.55, Math.abs(t) * 0.32));
      });
    };
    const ask = () => { if (!waiting) { waiting = true; requestAnimationFrame(turn); } };
    rail.addEventListener("scroll", ask, { passive: true });
    addEventListener("resize", ask);
    addEventListener("load", ask);
    ask();
  })();
})();

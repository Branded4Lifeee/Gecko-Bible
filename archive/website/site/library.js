/* The Library page: every book, with its date, its note and who counts it as
   Scripture. Everything shown comes from data.js. */
(() => {
  "use strict";

  const $ = (id) => document.getElementById(id);
  const make = (tag, props = {}, ...children) => {
    const node = Object.assign(document.createElement(tag), props);
    node.append(...children);
    return node;
  };

  const traditions = [["J", "Jewish"], ["P", "Protestant"], ["C", "Catholic"], ["O", "Orthodox"], ["E", "Ethiopian"]];
  const groups = [
    ["Old Testament", "#d9a441", ["Old Testament"], "The books of the Hebrew Bible, in the order Protestant Bibles print them."],
    ["Apocrypha", "#e0703a", ["Apocrypha"], "Books that Catholic, Orthodox or Ethiopian churches count as Scripture and most Protestant Bibles leave out."],
    ["New Testament", "#f1ead6", ["New Testament"], "The Gospels, Acts, the letters and Revelation."],
    ["Enoch and Jubilees", "#7fae56", ["Other writings"], "The books of Enoch, and Jubilees, which retells the story from Genesis into Exodus."],
    ["Twelve Patriarchs", "#c9915c", ["Twelve Patriarchs"], "The last words of Jacob’s twelve sons to their children."],
    ["Apostolic Fathers", "#6fb3c4", ["Apostolic Fathers"], "Letters and writings from the generations right after the apostles."],
    ["Other gospel writings", "#d4707a", ["Sayings & Gnostic", "Infancy & Mary", "Passion & Pilate", "Fragment Gospels"], "Gospels and sayings outside the four, with the stories of Jesus’s birth, trial and death as these books tell them."],
    ["Acts, letters and apocalypses", "#7d8fd6", ["Acts", "Letters", "Apocalypses"], "Acts of the apostles, letters and visions that did not join the New Testament."],
    ["Psalms and oracles", "#a784c9", ["Psalms & Odes", "Sibylline Oracles"], "Songs, and oracles spoken in the name of the Sibyl."],
    ["Josephus", "#c7b26b", ["Josephus"], "The histories of the Jewish priest and general Josephus, in Whiston’s English: the Antiquities, the Jewish War, Against Apion and his Life."],
  ];
  const after = (a, b) => {
    const x = a.split(".").map(Number), y = b.split(".").map(Number);
    return x[0] - y[0] || x[1] - y[1] || x[2] - y[2];
  };
  const fresh = (book) => Boolean(book[6]) && after(book[6], window.RELEASED || "0.0.0") > 0;

  const slug = (name) => name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "");
  const books = DATA.shelf.map((row) => {
    const [name, section, held, date, intro] = row;
    const group = groups.findIndex(([, , sections]) => sections.includes(section));
    const kept = traditions.filter(([letter]) => held.includes(letter)).map(([, title]) => title);
    const soon = fresh(row);
    const summary = make("summary", {},
      make("b", {}, name, soon ? make("span", { className: "soon", textContent: "Next update" }) : ""),
      make("em", { textContent: date }));
    const node = make("details", { id: slug(name) }, summary,
      make("div", {},
        make("p", { textContent: intro }),
        make("p", { className: "held", textContent: kept.length ? `In the Bible of: ${kept.join(", ")}.` : "Not in any of these five traditions’ Bibles." })));
    return { name, held, date, intro, group, node, text: `${name} ${date} ${intro}`.toLowerCase() };
  });

  const list = $("books");
  const heads = groups.map(([title, color, , blurb]) => {
    const count = make("span");
    const mark = make("i");
    mark.style.setProperty("--c", color);
    const holder = make("div", { className: "libgroup" },
      make("h2", {}, mark, title, count), make("p", { textContent: blurb }));
    list.append(holder);
    return { holder, count };
  });
  books.forEach((book) => heads[book.group].holder.append(book.node));

  const count = $("tally");
  const search = $("find");
  const chips = $("traditions");
  let tradition = "";

  const refresh = () => {
    const words = search.value.trim().toLowerCase().split(/\s+/).filter(Boolean);
    let shown = 0;
    const per = heads.map(() => 0);
    books.forEach((book) => {
      const ok = (!tradition || (tradition === "-" ? !book.held : book.held.includes(tradition))) &&
        words.every((w) => book.text.includes(w));
      book.node.hidden = !ok;
      if (ok) { shown++; per[book.group]++; }
    });
    heads.forEach((h, i) => {
      h.holder.hidden = per[i] === 0;
      h.count.textContent = ` ${per[i]}`;
    });
    const title = tradition === "-" ? "in none of the five" : traditions.find(([l]) => l === tradition)?.[1];
    count.textContent = shown === 0 ? "No book matches." :
      tradition || words.length ? `${shown} of ${books.length} books${title ? `, ${title === "in none of the five" ? title : `in the ${title} Bible`}` : ""}` : `${books.length} books`;
  };

  [["", "All"], ...traditions, ["-", "None of these"]].forEach(([letter, title]) => {
    const button = make("button", { type: "button", textContent: title });
    button.dataset.t = letter;
    button.setAttribute("aria-pressed", String(letter === ""));
    button.addEventListener("click", () => {
      tradition = letter;
      [...chips.children].forEach((b) => b.setAttribute("aria-pressed", String(b.dataset.t === letter)));
      refresh();
    });
    chips.append(button);
  });
  search.addEventListener("input", refresh);
  refresh();

  /* A link to one book opens it. */
  const open = () => {
    const target = document.getElementById(decodeURIComponent(location.hash.slice(1)));
    if (target && target.tagName === "DETAILS") {
      target.hidden = false;
      target.open = true;
      target.scrollIntoView();
    }
  };
  addEventListener("hashchange", open);
  open();
})();

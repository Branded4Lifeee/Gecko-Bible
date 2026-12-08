/* What every page of the site shares: the top bar, its menu on a phone, and
   the index that follows you down a long page. */
(() => {
  "use strict";

  const top = document.querySelector(".top");
  const solid = () => top.classList.toggle("solid", scrollY > 24);
  addEventListener("scroll", solid, { passive: true });
  solid();

  /* The menu on a phone closes when a page is chosen or the page is touched. */
  const menu = document.querySelector(".menu");
  if (menu) {
    menu.addEventListener("click", (event) => { if (event.target.closest("a")) menu.open = false; });
    document.addEventListener("click", (event) => { if (!menu.contains(event.target)) menu.open = false; });
    addEventListener("keydown", (event) => { if (event.key === "Escape") menu.open = false; });
  }

  /* An index beside a long page lights the part you are reading. */
  const index = document.querySelector("[data-spy]");
  if (index && "IntersectionObserver" in window) {
    const links = [...index.querySelectorAll("a[href^='#']")];
    const parts = links.map((a) => document.getElementById(a.hash.slice(1))).filter(Boolean);
    const seen = new Set();
    const mark = () => {
      const first = parts.find((p) => seen.has(p));
      links.forEach((a) => {
        if (first && a.hash === `#${first.id}`) a.setAttribute("aria-current", "true");
        else a.removeAttribute("aria-current");
      });
    };
    const watcher = new IntersectionObserver((entries) => {
      entries.forEach((e) => (e.isIntersecting ? seen.add(e.target) : seen.delete(e.target)));
      mark();
    }, { rootMargin: "-20% 0px -60% 0px" });
    parts.forEach((p) => watcher.observe(p));
  }
})();

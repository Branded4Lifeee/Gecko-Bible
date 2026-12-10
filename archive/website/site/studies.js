/* Copies the code of a study. */
(() => {
  "use strict";

  document.querySelectorAll("[data-copy]").forEach((button) => {
    const box = document.getElementById(button.dataset.copy);
    const said = button.parentElement.querySelector(".copied");
    const say = (text) => { if (said) said.textContent = text; };
    button.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(box.value);
        say("Copied. Open the app and paste it in.");
      } catch (error) {
        // Without clipboard access the code is selected to be copied by hand.
        box.focus();
        box.select();
        say("Select and copy the code.");
      }
      setTimeout(() => say(""), 6000);
    });
    box.addEventListener("focus", () => box.select());
  });
})();

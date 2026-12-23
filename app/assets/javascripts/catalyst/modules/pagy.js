import Pagy from "pagy";

document.addEventListener("turbo:load", () => Pagy.init());
document.addEventListener("turbo:frame-render", ({ target }) =>
  Pagy.init(target),
);

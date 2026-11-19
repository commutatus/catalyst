import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = [
    "step",
    "dot",
    "counter",
    "back",
    "next",
    "submit",
    "error",
  ];

  connect() {
    this.show(0);
  }

  next() {
    if (this.validate(this.current)) this.show(this.current + 1, true);
  }

  back() {
    this.show(this.current - 1, true);
  }

  goTo(event) {
    const index = Number(event.currentTarget.dataset.index);
    const unanswered = this.firstUnanswered;
    if (unanswered === -1 || index <= unanswered) {
      this.show(index, true);
    } else {
      this.show(unanswered, true);
      this.errorTarget.hidden = false;
    }
  }

  submit(event) {
    const unanswered = this.firstUnanswered;
    if (unanswered === -1) return;

    event.preventDefault();
    this.show(unanswered, true);
    this.errorTarget.hidden = false;
  }

  refresh() {
    this.dotTargets.forEach((dot, index) =>
      dot.classList.toggle(
        "is-answered",
        this.isAnswered(this.stepTargets[index]),
      ),
    );
    const current = this.stepTargets[this.current];
    if (!this.isRequired(current) || this.isAnswered(current))
      this.errorTarget.hidden = true;
  }

  clearOtherAnswer(event) {
    const otherAnswer = event.target
      .closest("fieldset")
      .querySelector("textarea");
    if (otherAnswer) otherAnswer.value = "";
  }

  clearOptions(event) {
    if (!event.target.value.trim()) return;
    event.target
      .closest("fieldset")
      .querySelectorAll('input[type="radio"]')
      .forEach((input) => (input.checked = false));
  }

  enter(event) {
    if (event.shiftKey || event.isComposing) return;

    event.preventDefault();
    if (this.isLast) {
      this.element.requestSubmit();
    } else {
      this.next();
    }
  }

  show(index, focus = false) {
    const last = index === this.stepTargets.length - 1;
    this.stepTargets.forEach((step, stepIndex) => {
      step.hidden = stepIndex !== index;
    });
    this.dotTargets.forEach((dot, dotIndex) =>
      dot.setAttribute("aria-current", dotIndex === index ? "step" : "false"),
    );
    if (this.hasCounterTarget)
      this.counterTarget.textContent = `${index + 1} of ${this.stepTargets.length}`;
    if (this.hasBackTarget) this.backTarget.hidden = index === 0;
    if (this.hasNextTarget) this.nextTarget.hidden = last;
    this.submitTarget.hidden = !last;
    this.errorTarget.hidden = true;
    this.refresh();
    if (focus)
      this.stepTargets[index].querySelector("input, textarea")?.focus();
  }

  validate(index) {
    const step = this.stepTargets[index];
    const valid = !this.isRequired(step) || this.isAnswered(step);
    this.errorTarget.hidden = valid;
    return valid;
  }

  isRequired(step) {
    return step.dataset.required !== "false";
  }

  isAnswered(step) {
    return (
      !!step.querySelector("input:checked") ||
      !!step.querySelector("textarea")?.value.trim()
    );
  }

  get current() {
    return this.stepTargets.findIndex((step) => !step.hidden);
  }

  get isLast() {
    return this.current === this.stepTargets.length - 1;
  }

  get firstUnanswered() {
    return this.stepTargets.findIndex(
      (step) => this.isRequired(step) && !this.isAnswered(step),
    );
  }
}

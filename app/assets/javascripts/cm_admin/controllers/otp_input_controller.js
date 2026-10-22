import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["digit", "value", "resendLink", "countdown"];
  static values = { resendSeconds: { type: Number, default: 30 } };

  connect() {
    this.digitTargets[0]?.focus();
    if (!this.hasResendLinkTarget) return;

    this.remaining = this.resendSecondsValue;
    this.renderTimer();
    this.timer = setInterval(() => this.tick(), 1000);
  }

  disconnect() {
    clearInterval(this.timer);
  }

  tick() {
    this.remaining -= 1;
    if (this.remaining <= 0) clearInterval(this.timer);
    this.renderTimer();
  }

  guardResend(event) {
    if (this.remaining > 0) event.preventDefault();
  }

  renderTimer() {
    const active = this.remaining > 0;
    this.resendLinkTarget.classList.toggle("disabled", active);
    this.resendLinkTarget.setAttribute("aria-disabled", active);
    if (!this.hasCountdownTarget) return;

    this.countdownTarget.hidden = !active;
    if (!active) return;

    const minutes = String(Math.floor(this.remaining / 60)).padStart(2, "0");
    const seconds = String(this.remaining % 60).padStart(2, "0");
    this.countdownTarget.textContent = `in ${minutes}:${seconds}`;
  }

  input(event) {
    const box = event.target;
    const digits = box.value.replace(/\D/g, "");

    if (event.inputType !== "insertText" && digits.length > 1) {
      this.fill(digits, this.digitTargets.indexOf(box));
      return;
    }

    box.value = digits.slice(-1);
    if (digits) this.focusAt(this.digitTargets.indexOf(box) + 1);
    this.sync();
  }

  keydown(event) {
    const index = this.digitTargets.indexOf(event.target);

    if (event.key === "Backspace" && !event.target.value) {
      event.preventDefault();
      this.clearAt(index - 1);
    } else if (event.key === "ArrowLeft") {
      event.preventDefault();
      this.focusAt(index - 1);
    } else if (event.key === "ArrowRight") {
      event.preventDefault();
      this.focusAt(index + 1);
    }
  }

  paste(event) {
    const digits = (event.clipboardData || window.clipboardData)
      .getData("text")
      .replace(/\D/g, "");
    if (!digits) return;

    event.preventDefault();
    this.fill(digits, this.digitTargets.indexOf(event.target));
  }

  select(event) {
    event.target.select();
  }

  fill(digits, startIndex) {
    const start = digits.length >= this.digitTargets.length ? 0 : startIndex;
    const boxes = this.digitTargets.slice(start);

    boxes.forEach((box, i) => {
      if (digits[i]) box.value = digits[i];
    });
    this.focusAt(start + Math.min(digits.length, boxes.length));
    this.sync();
  }

  clearAt(index) {
    const box = this.digitTargets[index];
    if (!box) return;

    box.value = "";
    box.focus();
    this.sync();
  }

  focusAt(index) {
    const last = this.digitTargets.length - 1;
    this.digitTargets[Math.max(0, Math.min(index, last))].focus();
  }

  sync() {
    this.valueTarget.value = this.digitTargets.map((box) => box.value).join("");
  }
}

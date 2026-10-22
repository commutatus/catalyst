import { Controller } from "@hotwired/stimulus";

// The OTP field itself is Bootstrap 6's OTP input (`.otp[data-bs-otp]`); this controller
// focuses it and runs the resend countdown.
export default class extends Controller {
  static targets = ["otp", "resendLink", "countdown"];
  static values = { resendSeconds: { type: Number, default: 30 } };

  connect() {
    if (this.hasOtpTarget) bootstrap.OtpInput.getOrCreateInstance(this.otpTarget).focus();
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
}

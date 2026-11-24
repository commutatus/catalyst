import { Controller } from "@hotwired/stimulus";

import { buildE164Number } from "cm_admin/controllers/form_validation_controller";

export default class extends Controller {
  connect() {
    const phoneWrapper = this.element.querySelector('[data-auth-mode="phone"]');
    const emailWrapper = this.element.querySelector('[data-auth-mode="email"]');

    if (phoneWrapper && emailWrapper) {
      this.phoneWrapper = phoneWrapper;
      this.emailWrapper = emailWrapper;
      this.phoneInput = phoneWrapper.querySelector("[data-auth-field='phone']");
      this.emailInput = emailWrapper.querySelector("[data-auth-field='email']");
      this.setMode("phone");
    }
  }

  toggle(event) {
    event.preventDefault();
    this.setMode(event.target.dataset.authToggle);
  }

  setMode(mode) {
    const showPhone = mode === "phone";
    this.phoneWrapper.classList.toggle("hidden", !showPhone);
    this.emailWrapper.classList.toggle("hidden", showPhone);
    this.phoneInput.disabled = !showPhone;
    this.emailInput.disabled = showPhone;

    const target = showPhone ? this.phoneInput : this.emailInput;
    setTimeout(() => target.focus(), 0);
  }

  submit() {
    this.syncMirrorFields();
    this.convertPhoneToE164();
  }

  syncMirrorFields() {
    this.element.querySelectorAll("[data-auth-field]").forEach((input) => {
      const fieldType = input.dataset.authField;
      this.element
        .querySelectorAll(`[data-auth-mirror="${fieldType}"]`)
        .forEach((mirror) => {
          mirror.value = input.value;
        });
    });
  }

  convertPhoneToE164() {
    const phoneInput = this.element.querySelector('input[type="tel"]');
    if (!phoneInput || !phoneInput.itiInstance) return;

    const value = phoneInput.value;
    if (!value) return;

    let e164Number;
    try {
      if (window.intlTelInputUtils) {
        e164Number = phoneInput.itiInstance.getNumber(
          window.intlTelInputUtils.numberFormat.E164,
        );
      }
    } catch {
      // fall through to manual build
    }

    if (!e164Number) {
      const countryData = phoneInput.itiInstance.getSelectedCountryData();
      e164Number = countryData.dialCode
        ? buildE164Number(phoneInput.itiInstance, value)
        : value;
    }

    phoneInput.value = e164Number;
  }
}

import $ from "jquery";
import { buildE164Number } from "cm_admin/modules/form_validation";

const toE164 = (iti, value) => {
  if (!value) return "";

  let e164;
  try {
    if (window.intlTelInputUtils) {
      e164 = iti.getNumber(window.intlTelInputUtils.numberFormat.E164);
    }
  } catch (_e) {
    // fall through to manual build
  }

  if (!e164) {
    const countryData = iti.getSelectedCountryData();
    e164 = countryData.dialCode ? buildE164Number(iti, value) : value;
  }

  return e164;
};

const initAuthSessionForm = () => {
  const authForm = document.querySelector("form[data-auth-form]");
  if (!authForm) return;

  const phoneWrapper = authForm.querySelector('[data-auth-mode="phone"]');
  const emailWrapper = authForm.querySelector('[data-auth-mode="email"]');

  if (phoneWrapper && emailWrapper) {
    const phoneInput = phoneWrapper.querySelector("[data-auth-field='phone']");
    const emailInput = emailWrapper.querySelector("[data-auth-field='email']");
    const toggleBtns = authForm.querySelectorAll("[data-auth-toggle]");

    const setMode = (mode) => {
      const showPhone = mode === "phone";
      phoneWrapper.classList.toggle("hidden", !showPhone);
      emailWrapper.classList.toggle("hidden", showPhone);
      phoneInput.disabled = !showPhone;
      emailInput.disabled = showPhone;

      const target = showPhone ? phoneInput : emailInput;
      setTimeout(() => target.focus(), 0);
    };

    toggleBtns.forEach((btn) => {
      btn.addEventListener("click", (e) => {
        e.preventDefault();
        setMode(btn.dataset.authToggle);
      });
    });

    authForm.addEventListener("submit", () => {
      if (phoneInput.disabled || !phoneInput.itiInstance) return;
      phoneInput.value = toE164(phoneInput.itiInstance, phoneInput.value);
    });

    setMode("phone");
  } else {
    authForm.addEventListener("submit", () => {
      const phoneInput = authForm.querySelector('input[type="tel"]');
      if (!phoneInput || !phoneInput.itiInstance) return;
      phoneInput.value = toE164(phoneInput.itiInstance, phoneInput.value);
    });
  }
};

$(document).on("turbo:load", initAuthSessionForm);

import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["input", "clearBtn"];

  connect() {
    const el = this.inputTarget;
    const isDateTime = el.dataset.behaviour === "date-time";
    const floatingWrapper = el.closest(".form-floating");

    const toggleFloatingLabel = (hasValue) => {
      if (!floatingWrapper) return;
      floatingWrapper.classList.toggle("active", hasValue);
    };

    const options = {
      altInput: true,
      altInputClass: "field-control",
      dateFormat: isDateTime ? "d-m-Y H:i" : "d-m-Y",
      altFormat: isDateTime
        ? (window.cmAdminConfig?.displayDateTimeFormat ?? "d M Y H:i")
        : (window.cmAdminConfig?.displayDateFormat ?? "d M Y"),
      enableTime: isDateTime,
      allowInput: !el.hasAttribute("readonly"),
      onReady: (_selectedDates, _dateStr, fp) => {
        if (floatingWrapper) {
          fp.altInput.placeholder = " ";
        }
        toggleFloatingLabel(fp.selectedDates.length > 0);
      },
      onOpen: (_selectedDates, _dateStr, fp) => {
        toggleFloatingLabel(true);
      },
      onChange: (selectedDates) => {
        this.toggleClearBtn(selectedDates.length > 0);
        toggleFloatingLabel(selectedDates.length > 0);
      },
      onClose: (selectedDates, _dateStr, fp) => {
        // flatpickr sets altInput to readonly when allowInput is true (prevents
        // mobile keyboard on open). Reset it on close so manual entry still works.
        $(fp.altInput).prop("readonly", false);
        $(fp.altInput).trigger("blur");
        toggleFloatingLabel(selectedDates.length > 0);
      },
    };

    this.fp = flatpickr(el, options);
  }

  disconnect() {
    if (this.fp) {
      this.fp.destroy();
      this.fp = null;
    }
  }

  clear() {
    if (this.fp) this.fp.clear();
  }

  toggleClearBtn(show) {
    this.clearBtnTargets[0]?.classList.toggle("hidden", !show);
  }
}

import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  static targets = ["input", "clearBtn"];

  connect() {
    const el = this.inputTarget;
    const isDateTime = el.dataset.behaviour === "date-time";

    const options = {
      altInput: true,
      altInputClass: "field-control",
      dateFormat: isDateTime ? "d-m-Y H:i" : "d-m-Y",
      altFormat: isDateTime
        ? (window.cmAdminConfig?.displayDateTimeFormat ?? "d M Y H:i")
        : (window.cmAdminConfig?.displayDateFormat ?? "d M Y"),
      enableTime: isDateTime,
      allowInput: !el.hasAttribute("readonly"),
      onChange: (selectedDates) => {
        this.toggleClearBtn(selectedDates.length > 0);
      },
      onClose: (_selectedDates, _dateStr, fp) => {
        // flatpickr sets altInput to readonly when allowInput is true (prevents
        // mobile keyboard on open). Reset it on close so manual entry still works.
        $(fp.altInput).prop("readonly", false);
        $(fp.altInput).trigger("blur");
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

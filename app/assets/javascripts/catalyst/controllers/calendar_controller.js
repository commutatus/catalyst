import { Controller } from "@hotwired/stimulus";

// Jumps the calendar view to the month picked in the month and year selects.
export default class extends Controller {
  static targets = ["month", "year"];
  static values = { url: String, placeholder: String };

  jump() {
    const month = `${this.yearTarget.value}-${this.monthTarget.value}`;
    const url = this.urlValue.replace(this.placeholderValue, month);
    Turbo.visit(url, { frame: "index_records", action: "advance" });
  }
}

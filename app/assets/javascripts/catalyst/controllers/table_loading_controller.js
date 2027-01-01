import { Controller } from "@hotwired/stimulus";

const RECORD_FRAMES =
  "turbo-frame#index_records, turbo-frame#associated_records";
const EDIT_CONTROLS =
  '.index-table [data-controller~="inline-edit"], .index-table .check-box-space';
// Fast responses would otherwise make the loading state flicker.
const MIN_VISIBLE_MS = 600;
const LOADED_EFFECT_MS = 1600;

export default class extends Controller {
  connect() {
    this.requestId = 0;
  }

  disconnect() {
    this.reset();
  }

  start({ target }) {
    if (!target.matches(RECORD_FRAMES) || !target.querySelector(".index-table"))
      return;

    this.requestId += 1;
    this.startedAt = performance.now();
    this.showState("loading");
  }

  hold(event) {
    if (!this.loading || !event.target.matches(RECORD_FRAMES)) return;

    this.renderedRequestId = this.requestId;
    const remaining = MIN_VISIBLE_MS - (performance.now() - this.startedAt);
    if (remaining <= 0) return;

    event.preventDefault();
    // Not cleared on reset: Turbo waits for resume before it renders the frame again.
    setTimeout(() => event.detail.resume(), remaining);
  }

  finish({ target }) {
    if (!this.loading || !target.matches(RECORD_FRAMES)) return;
    // A newer request started while this response was held, so keep loading.
    if (this.renderedRequestId !== this.requestId) return;

    this.showState("loaded");
    this.timer = setTimeout(() => this.reset(), LOADED_EFFECT_MS);
  }

  reset() {
    this.showState(null);
  }

  showState(state) {
    clearTimeout(this.timer);
    if (state) this.element.dataset.tableLoading = state;
    else delete this.element.dataset.tableLoading;

    // Replacing the rows would save a half-typed edit and drop new selections.
    this.element.querySelectorAll(EDIT_CONTROLS).forEach((control) => {
      control.inert = this.loading;
    });
  }

  get loading() {
    return this.element.dataset.tableLoading === "loading";
  }
}

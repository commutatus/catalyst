import { Controller } from "@hotwired/stimulus";

import { selectComboboxValues } from "catalyst/controllers/select_controller";

export default class extends Controller {
  static targets = ["video", "speed"];

  changeSpeed() {
    const rate = parseFloat(this.speedTarget.value);
    if (!Number.isFinite(rate)) return;

    this.videoTarget.defaultPlaybackRate = rate;
    this.videoTarget.playbackRate = rate;
  }

  syncSpeed() {
    const rate = String(this.videoTarget.playbackRate);
    const hasOption = this.speedTarget.nextElementSibling?.querySelector(
      `.menu-item[data-bs-value="${CSS.escape(rate)}"]`,
    );
    if (hasOption) selectComboboxValues(this.speedTarget, [rate]);
  }
}

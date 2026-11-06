import { Controller } from "@hotwired/stimulus";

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
    const hasOption = Array.from(this.speedTarget.options).some(
      (option) => option.value === rate,
    );
    if (hasOption) this.speedTarget.value = rate;
  }
}

import { Controller } from "@hotwired/stimulus";

import { recordOnboardingEvent } from "catalyst/utils/onboarding";

// Lets a dialog opened by a step appear before Driver.js measures the next target.
const OPEN_DELAY_MS = 400;

// Runs the Driver.js tour the layout renders for `?ct_tour=<key>`.
export default class extends Controller {
  static values = { key: String, steps: Array };

  async connect() {
    // A Turbo preview renders before the real page; it gets replaced, so only its render starts the tour.
    if (document.documentElement.hasAttribute("data-turbo-preview")) return;

    // Turbo can restore this page from its cache after the tour, without the param.
    const url = new URL(window.location.href);
    if (url.searchParams.get("ct_tour") !== this.keyValue) return;

    const { driver } = await import("driver.js");
    if (!this.element.isConnected) return;

    url.searchParams.delete("ct_tour");
    window.history.replaceState(window.history.state, "", url);
    recordOnboardingEvent(this.keyValue, "announce");

    this.driver = driver({
      showProgress: true,
      steps: this.stepsValue.map((step, index) =>
        this.driverStep(step, index === this.stepsValue.length - 1),
      ),
      onHighlighted: () => this.highlighted(),
      // Driver.js removes its popover from document.body before drawing the next step.
      onDeselected: () =>
        document.body.append(document.querySelector(".driver-popover")),
    });
    this.driver.drive();
  }

  disconnect() {
    if (this.driver?.isActive()) this.driver.destroy();
  }

  driverStep(step, last) {
    const clickSelector =
      step.click_on_next === true ? step.target : step.click_on_next;
    const popover = { title: step.title, description: step.description };
    if (clickSelector || last) {
      popover.onNextClick = () => {
        if (clickSelector) document.querySelector(clickSelector)?.click();
        if (last) {
          this.driver.destroy();
          recordOnboardingEvent(this.keyValue, "complete");
        } else {
          setTimeout(() => this.driver.moveNext(), OPEN_DELAY_MS);
        }
      };
    }
    return { element: step.target, popover };
  }

  highlighted() {
    const active = this.driver.getActiveElement();
    // Driver.js marks the highlight only when its 400ms move ends, so a quicker Next leaves the old one marked.
    document.querySelectorAll(".driver-active-element").forEach((element) => {
      if (element !== active)
        element.classList.remove(
          "driver-active-element",
          "driver-no-interaction",
        );
    });
    // A modal <dialog> sits above any z-index, so the popover must move into it.
    const dialog = active?.closest(":modal");
    if (dialog) dialog.append(document.querySelector(".driver-popover"));
  }
}

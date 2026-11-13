import { Controller } from "@hotwired/stimulus";
import getConsumer from "cm_admin/modules/cable";

// Shows CmAdmin.notify notifications: toasts in this stack, banners at the top of the page.
// The channel sends the waiting ones on subscribe and on request, and realtime ones as they happen.
export default class extends Controller {
  static values = { stream: String };

  connect() {
    if (!this.streamValue) return;

    this.subscription = getConsumer().subscriptions.create(
      { channel: "CmAdmin::NotificationChannel", stream: this.streamValue },
      { received: (notification) => this.show(notification) },
    );
    // The stack survives Turbo visits, so each new page asks for what arrived since the last one.
    this.requestPending = () => this.subscription.perform("pending");
    document.addEventListener("turbo:load", this.requestPending);
  }

  disconnect() {
    document.removeEventListener("turbo:load", this.requestPending);
    this.subscription?.unsubscribe();
  }

  show({ id, display, html }) {
    if (document.querySelector(`[data-notification-id="${id}"]`)) return;

    const template = document.createElement("template");
    template.innerHTML = html.trim();
    const element = template.content.firstElementChild;
    const bannerSlot =
      display === "banner" &&
      document.querySelector('[data-behaviour="action-alerts-container"]');

    if (bannerSlot) {
      bannerSlot.prepend(element);
    } else {
      // A banner on a page without an alerts area is shown in the stack instead.
      this.element.append(element);
      if (display !== "banner") window.showCmToast(element);
    }
    this.subscription.perform("seen", { id });
  }
}

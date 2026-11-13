import { Controller } from "@hotwired/stimulus";
import * as bootstrap from "bootstrap";
import getConsumer from "cm_admin/modules/cable";

// Shows notifications pushed by CmAdmin.notify as stacked toasts.
export default class extends Controller {
  static values = { stream: String };

  connect() {
    if (!this.streamValue) return;

    this.subscription = getConsumer().subscriptions.create(
      { channel: "CmAdmin::NotificationChannel", stream: this.streamValue },
      { received: ({ html }) => this.show(html) },
    );
  }

  disconnect() {
    this.subscription?.unsubscribe();
  }

  show(html) {
    this.element.insertAdjacentHTML("beforeend", html);
    const toast = this.element.lastElementChild;
    toast.addEventListener("hidden.bs.toast", () => toast.remove(), {
      once: true,
    });
    bootstrap.Toast.getOrCreateInstance(toast).show();
  }
}

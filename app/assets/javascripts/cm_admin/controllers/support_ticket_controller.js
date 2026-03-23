import { Controller } from "@hotwired/stimulus";

export default class extends Controller {
  connect() {
    const browserNameField = this.element.querySelector('[data-cm-id="browser_name"]');
    const browserVersionField = this.element.querySelector('[data-cm-id="browser_version"]');

    if (!browserNameField && !browserVersionField) {
      return;
    }

    const browser = this.detectBrowser();

    if (browserNameField && !browserNameField.value) {
      browserNameField.value = browser.name;
    }

    if (browserVersionField && !browserVersionField.value) {
      browserVersionField.value = browser.version;
    }
  }

  detectBrowser() {
    const ua = navigator.userAgent || "";

    const edgeMatch = ua.match(/Edg\/([0-9.]+)/);
    if (edgeMatch) return { name: "Edge", version: edgeMatch[1] };

    const chromeMatch = ua.match(/Chrome\/([0-9.]+)/);
    if (chromeMatch && !ua.includes("OPR/") && !ua.includes("Edg/")) {
      return { name: "Chrome", version: chromeMatch[1] };
    }

    const firefoxMatch = ua.match(/Firefox\/([0-9.]+)/);
    if (firefoxMatch) return { name: "Firefox", version: firefoxMatch[1] };

    const safariMatch = ua.match(/Version\/([0-9.]+).*Safari/);
    if (safariMatch && !ua.includes("Chrome/")) {
      return { name: "Safari", version: safariMatch[1] };
    }

    return { name: "Unknown", version: "" };
  }
}

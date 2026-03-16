console.log("Support ticket module loaded");
$(document).on("turbo:load", function () {
  console.log("Inside turbo load");
  const url = new URL(window.location.href);

  if (!url.pathname.endsWith("/cm_support_tickets/new")) {
    return;
  }

  const browserNameField = $('[data-cm-id="browser_name"]');
  const browserVersionField = $('[data-cm-id="browser_version"]');

  if (browserNameField.length === 0 && browserVersionField.length === 0) {
    return;
  }

  function detectBrowser() {
    const ua = navigator.userAgent || "";

    const edgeMatch = ua.match(/Edg\/([0-9\.]+)/);
    if (edgeMatch) return { name: "Edge", version: edgeMatch[1] };

    const chromeMatch = ua.match(/Chrome\/([0-9\.]+)/);
    if (chromeMatch && !ua.includes("OPR/") && !ua.includes("Edg/")) {
      return { name: "Chrome", version: chromeMatch[1] };
    }

    const firefoxMatch = ua.match(/Firefox\/([0-9\.]+)/);
    if (firefoxMatch) return { name: "Firefox", version: firefoxMatch[1] };

    const safariMatch = ua.match(/Version\/([0-9\.]+).*Safari/);
    if (safariMatch && !ua.includes("Chrome/")) {
      return { name: "Safari", version: safariMatch[1] };
    }

    return { name: "Unknown", version: "" };
  }

  const browser = detectBrowser();

  if (browserNameField.length > 0 && !browserNameField.val()) {
    browserNameField.val(browser.name);
  }

  if (browserVersionField.length > 0 && !browserVersionField.val()) {
    browserVersionField.val(browser.version);
  }
});


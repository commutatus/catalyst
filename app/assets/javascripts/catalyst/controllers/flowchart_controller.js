import { Controller } from "@hotwired/stimulus";

let mermaidLoader;

// Turbo runs body <script> tags asynchronously, so load Mermaid once on demand instead.
const loadMermaid = (src) => {
  if (window.mermaid) return Promise.resolve(window.mermaid);
  mermaidLoader ||= new Promise((resolve, reject) => {
    const script = document.createElement("script");
    script.src = src;
    script.addEventListener("load", () => resolve(window.mermaid));
    script.addEventListener("error", reject);
    document.head.append(script);
  });
  return mermaidLoader;
};

export default class extends Controller {
  static targets = ["diagram"];
  static values = { src: String };

  async connect() {
    if (this.diagramTarget.dataset.processed) return;

    try {
      const mermaid = await loadMermaid(this.srcValue);
      mermaid.initialize({
        startOnLoad: false,
        theme: "base",
        themeVariables: {
          fontFamily: getComputedStyle(this.element).fontFamily,
          fontSize: "14px",
          primaryColor: "#ffffff",
          primaryTextColor: "#212529",
          primaryBorderColor: "#d9dee3",
          lineColor: "#9ca7ae",
        },
        flowchart: {
          curve: "basis",
          htmlLabels: true,
          padding: 14,
          nodeSpacing: 40,
          rankSpacing: 48,
          useMaxWidth: true,
        },
      });
      await mermaid.run({ nodes: [this.diagramTarget] });
      this.roundCorners();
      this.element.classList.add("ct-flowchart--ready");
    } catch (error) {
      console.error("Flowchart failed to render", error);
      this.element.classList.add("ct-flowchart--error");
    }
  }

  // Mermaid draws square boxes for `A[...]` nodes; soften them to match Catalyst cards.
  roundCorners() {
    this.diagramTarget.querySelectorAll(".node rect").forEach((rect) => {
      rect.setAttribute("rx", 10);
      rect.setAttribute("ry", 10);
    });
  }
}

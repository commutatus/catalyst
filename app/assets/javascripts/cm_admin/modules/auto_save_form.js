document.addEventListener("turbo:load", () => {
  const forms = document.querySelectorAll("form[data-auto-save]");

  forms.forEach(form => {
    const formId = form.getAttribute("data-auto-save-id") || form.action;

    const serialize = () => {
      const data = {};
      const inputs = form.querySelectorAll("[data-model-prefix][data-cm-id]");
      inputs.forEach(input => {
        const modelPath = input.dataset.modelPrefix;
        const attr = input.dataset.cmId;
        const key = `${modelPath}.${attr}`;
        data[key] = input.value;
      });
      return data;
    };

    const restore = () => {
      const savedData = localStorage.getItem(formId);
      if (!savedData) return;

      const values = JSON.parse(savedData);
      Object.entries(values).forEach(([key, value]) => {
        const [modelPath, attr] = key.split(/\.(?=[^.]+$)/); // Split on last '.'
        const input = form.querySelector(`[data-model-prefix="${modelPath}"][data-cm-id="${attr}"]`);
        if (input) input.value = value;
      });
    };

    restore();

    form.addEventListener("input", () => {
      localStorage.setItem(formId, JSON.stringify(serialize()));
    });

    form.addEventListener("submit", () => localStorage.removeItem(formId));
    form.querySelectorAll("[data-auto-save-cancel]").forEach(btn =>
      btn.addEventListener("click", () => localStorage.removeItem(formId))
    );

    // Restore when cocoon adds new fields
    form.addEventListener("cocoon:after-insert", () => {
        restore(); // Ensure DOM is fully rendered before applying values
    });
  });
});
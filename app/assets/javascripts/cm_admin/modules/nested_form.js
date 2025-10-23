$(document).on("click", '[data-section="clone-row-item"]', function (e) {
  e.stopPropagation();
  const element = $(this).closest(".nested-fields");
  const table_name = $(this).data("table-name");
  const nested_wrapper = $(this).closest(".nested-field-wrapper");
  const selectValues = {};
  const tomSelectSelector = "select.tomselect";
  const cloned_el = element.clone();
  const newId = new Date().getTime();
  const nameRegex = new RegExp(
    `(\\[${table_name}_attributes\\])\\[\\d+\\]`,
    "g"
  );
  const idRegex = new RegExp(`(${table_name}_attributes_)(\\d+)`, "g");
  if (element.length > 0 && cloned_el.length > 0) {
    element.find(tomSelectSelector).each(function (i, el) {
      const $el = $(el);
      selectValues[$el.attr("name")] = $el.val();
      if (el.tomselect) {
        el.tomselect.destroy();
      }
    });
    cloned_el.find(".ts-wrapper").remove();
    cloned_el.find(tomSelectSelector).removeClass("tomselect").show();

    nested_wrapper
      .find("[data-association-insertion-template]")
      .each(function () {
        const template = $(this).data("association-insertion-template");
        let newTemplate = template
          .replace(nameRegex, `[$1][${newId}]`)
          .replaceAll("[[", "[")
          .replaceAll("]]", "]");
        newTemplate = newTemplate.replace(
          idRegex,
          `${table_name}_attributes_${newId}`
        );
        $(this).attr("data-association-insertion-template", newTemplate);
      });
    cloned_el.find("input, select, textarea").each(function () {
      const $input_field = $(this);

      // Replace name
      const name = $input_field.attr("name");
      if (name && nameRegex.test(name)) {
        const newName = name
          .replace(nameRegex, `[$1][${newId}]`)
          .replaceAll("[[", "[")
          .replaceAll("]]", "]");
        $input_field.attr("name", newName);
        if ($input_field.is("select") && selectValues[name]) {
          $input_field.val(selectValues[name]); // set the cloned select value
        }
        if ($input_field.is('input[type="hidden"]')) {
          $input_field.val("");
        }
      }

      // Replace id
      const id = $input_field.attr("id");
      const value = $input_field.val();
      if (id && idRegex.test(id)) {
        const newIdAttr = id.replace(
          idRegex,
          `${table_name}_attributes_${newId}`
        );
        $input_field.attr("id", newIdAttr);
        $input_field.val(value);
      }
    });
    const nestedFormBody = $(this).closest('[data-section="nested-form-body"]');
    if ($(this).data("display-type") === "table") {
      nestedFormBody.append(cloned_el);
    } else {
      nestedFormBody.find(".links").before(cloned_el);
    }
    // Re-initialize Tom Select and restore values
    const tomSelectEls = cloned_el.add(element).find(".tom-select");
    tomSelectEls.each(function () {
      const el = this;
      const $el = $(this);

      enableTomSelect(el);

      // Re-apply the value after tom select init
      if ($el.val() && el.tomselect) {
        el.tomselect.setValue($el.val());
      }
    });
  }
});

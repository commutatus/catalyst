import { Turbo } from "@hotwired/turbo-rails";

import { addComboboxOption } from "catalyst/controllers/select_controller";
import { queryAll } from "catalyst/utils/dom";

// <turbo-stream action="add_combobox_option" data-field-id data-field-name
// data-value data-label>: sent after a drawer creates a record, to add it to
// the combobox the drawer was opened from and select it.
Turbo.StreamActions.add_combobox_option = function () {
  const { fieldId, fieldName, value, label } = this.dataset;
  if (!value) return;

  // Rows added by nested forms get new ids, so fall back to the field name.
  let fields = fieldId ? queryAll(`#${CSS.escape(fieldId)}`) : [];
  if (!fields.length && fieldName) {
    fields = queryAll(`[id$="_${CSS.escape(fieldName)}"]`);
  }
  fields
    .filter((field) => field.matches(".combobox-toggle"))
    .forEach((toggle) => addComboboxOption(toggle, value, label || value));
};

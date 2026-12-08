---
title: Unsaved Changes
sidebar_label: 🧷 Unsaved Changes
description: Warn admins before leaving forms with unsaved changes.
sidebar_position: 11
---

# Unsaved Changes

Catalyst-generated forms always include unsaved-change detection; no resource configuration is required.

Changing a form and then refreshing, closing the tab, or starting Turbo navigation asks for confirmation. Catalyst compares the form's current submittable state with the state it had when rendered, so text inputs, selects, checkboxes, file inputs, hidden fields and rich text content are covered without extra JavaScript.

## Behavior

- Successful submissions do not prompt; Turbo and asynchronous saves mark the current state as saved.
- Failed validations do not mark the form as saved, so the original dirty state is retained.
- Direct-upload confirmation takes precedence over the unsaved-changes confirmation.
- Each form is tracked independently.
- Programmatic value changes are included automatically because the form is serialized when navigation starts.
- Internal fields can be excluded by adding `data-unsaved-changes-ignore` to the input.

## Custom asynchronous saves

After saving a form through custom JavaScript without a Turbo form submission, mark its current state as clean:

```js
form.dispatchEvent(new CustomEvent("unsaved-changes:saved"));
```

## Related

- [New page](./new-page.md)
- [Edit page](./edit-page.md)
- [Progressive forms](../actions/progressive-form.md)

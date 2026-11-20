---
title: cmSelect JavaScript API
sidebar_label: ⚡ cmSelect JavaScript API
description: Initialise TomSelect dropdowns from your own JavaScript with window.cmSelect, optionally loading options from a URL.
sidebar_position: 8
doc_type: helper
---

# cmSelect JavaScript API

`window.cmSelect` initialises a TomSelect dropdown on a `<select>` element, optionally loading its options from a URL. cm-admin uses it for every select field; call it yourself for selects you render in custom partials or JavaScript.

:::tip
For form fields declared with `form_field`, you don't need JavaScript: use [`options_url`](./select-options.md#load-options-from-a-url). It replaces the old `ajax_url` option.
:::

## Quick example

```javascript
window.cmSelect("#my-select", { url: "/admin/users/options" });
```

## Usage

Pass a `<select>` element or a selector — one element at a time:

```javascript
window.cmSelect(document.querySelector("#my-select"));
window.cmSelect("#my-select");
```

- The default search query parameter is `search`.
- To set the value manually, use `element.tomselect.setValue(value)`.

## Options

| Option               | Type       | Description                                                                                         |
| -------------------- | ---------- | --------------------------------------------------------------------------------------------------- |
| `url`                | `String`   | The endpoint URL to fetch options from. When provided, enables Fetch mode.                          |
| `queryData`          | `Object`   | Additional query parameters to append to the URL.                                                   |
| `onSuccess`          | `Function` | Callback function called with the response data on successful fetch.                                |
| `onError`            | `Function` | Callback function called with the error on fetch failure.                                           |
| `reinitializeSelect` | `Boolean`  | Default: `true`. Whether to reinitialize the TomSelect instance (destroy current and reinitialize). |

## Response format

The endpoint must return an array of objects with `id` and `title` keys:

| Key     | Type              | Description                      |
| ------- | ----------------- | -------------------------------- |
| `id`    | `String`/`Number` | The value stored on selection.   |
| `title` | `String`          | The label shown in the dropdown. |

```json
[
  { "id": 1, "title": "User One" },
  { "id": 2, "title": "User Two" },
  { "id": 3, "title": "User Three" }
]
```

```ruby
users.map { |user| { id: user.id, title: user.name } }
```

:::note
If a TomSelect instance already exists on the element, it is destroyed and re-initialised with the new configuration (see `reinitializeSelect`).
:::

## Recipes

### Load options from a URL

```javascript
window.cmSelect(element, {
  url: "/cm_admin/users/options"
});
```

### Extra query parameters and callbacks

```javascript
window.cmSelect(element, {
  url: "/cm_admin/users/options",
  queryData: {
    some_id: 3,
    some_val: 5
  },
  onSuccess: function (data) {
    console.log("Data loaded:", data);
  },
  onError: function (error) {
    console.error("Failed to load:", error);
  }
});
```

## Related

- [Select options](./select-options.md)
- [Form fields](./form-fields.md)

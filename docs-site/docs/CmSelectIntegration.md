# cmSelect Integration 🎯

This module provides a wrapper around TomSelect for creating dynamic select dropdowns with Fetch support.

:::warning Important
**With cmSelect, `ajax_url` is changed to `options_url`**
:::

## Overview

`window.cmSelect` is a global function that initializes TomSelect on a given element with optional fetch configuration for fetching options dynamically.

## Basic Usage

### Manual Initialization

1. Pass element to `window.cmSelect`, like `window.cmSelect(document.querySelector("#my-select"), ...);`
2. Pass a selector to `window.cmSelect`, like `window.cmSelect("#my-select", ...);`
3. It works on a single select element at a time.
4. Default search parameters is `search`
5. To set the value of the select manually from JavaScript, use `element.tomselect.setValue(value)`

```javascript
window.cmSelect(document.querySelector("#my-select"));
window.cmSelect("#my-select");
```

## Fetch Configuration

### Basic Fetch Setup

```javascript
window.cmSelect(element, {
  url: "/cm_admin/users/options"
});
```

### Full Options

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

## Options Reference

| Option               | Type       | Description                                                                                         |
| -------------------- | ---------- | --------------------------------------------------------------------------------------------------- |
| `url`                | `String`   | The endpoint URL to fetch options from. When provided, enables Fetch mode.                          |
| `queryData`          | `Object`   | Additional query parameters to append to the URL.                                                   |
| `onSuccess`          | `Function` | Callback function called with the response data on successful fetch.                                |
| `onError`            | `Function` | Callback function called with the error on fetch failure.                                           |
| `reinitializeSelect` | `Boolean`  | Default: `true`. Whether to reinitialize the TomSelect instance (destroy current and reinitialize). |

## Response Convention

The server endpoint **must** return an array of hashes with `id` and `title` keys:

| Key     | Type              | Description                          |
| ------- | ----------------- | ------------------------------------ |
| `id`    | `String`/`Number` | The value to be stored on selection. |
| `title` | `String`          | The label displayed in the dropdown. |

**Example Response:**

```json
[
  { "id": 1, "title": "User One" },
  { "id": 2, "title": "User Two" },
  { "id": 3, "title": "User Three" }
]
```

**Ruby Example:**

```ruby
users.map { |user| { id: user.id, title: user.name } }
```

💡 **Note**: If a TomSelect instance already exists on the element, it will be destroyed and re-initialized with the new configuration.

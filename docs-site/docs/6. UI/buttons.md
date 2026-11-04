# Buttons

## Overview

CmAdmin provides a set of custom button classes built on top of Bootstrap 6. These custom classes ensure consistent styling across the admin panel while leveraging Bootstrap's button foundation.

:::warning Important
**Do not use Bootstrap button classes directly** (e.g., `btn-outline theme-primary`, `btn-solid theme-primary`). Always use CmAdmin's custom button classes listed below to maintain design consistency.
:::

## Available Button Classes

| Class             | Description                                         | Based On                    |
| ----------------- | --------------------------------------------------- | --------------------------- |
| `btn-cta`         | Primary call-to-action button with solid background | `btn-solid theme-primary`   |
| `btn-primary`     | Primary outlined button                             | `btn-outline theme-primary` |
| `btn-secondary`   | Secondary outlined button                           | `btn-outline theme-inverse` |
| `btn-ghost`       | Light/subtle button                                 | `btn-subtle theme-secondary`|
| `btn-transparent` | Fully transparent button                            | Transparent background      |
| `btn-danger`      | Danger/destructive action button                    | `btn-outline theme-danger`  |
| `btn-link`        | Link-styled button with underline                   | `btn-link`                  |
| `btn-dark`        | Dark outlined button                                | `btn-outline theme-inverse` |
| `btn-loading`     | Disabled state for loading actions                  | `btn-solid theme-primary`, disabled |

### Preview

![Button Classes Demo](/img/buttons-demo.png)

## Usage

### Basic Usage

```html
<button class="btn-cta">Save Changes</button>
<button class="btn-primary">Edit</button>
<button class="btn-secondary">Cancel</button>
<button class="btn-danger">Delete</button>
```

### With Icons

All button classes include `btn-icon-spacing` which provides proper spacing when using icons alongside text:

```html
<button class="btn-cta">
  <i class="fa fa-save"></i>
  Save
</button>

<button class="btn-danger">
  <i class="fa fa-trash"></i>
  Delete
</button>
```

## Button Class Details

### `btn-cta`

The main call-to-action button. Use for primary actions like "Save", "Submit", or "Create".

- **Appearance:** Solid primary color background with white text
- **Hover:** Slightly darker shade

### `btn-primary`

An outlined version of the primary button. Use for secondary emphasis actions.

- **Appearance:** Primary color outline with primary color text

### `btn-secondary`

A neutral outlined button. Use for less prominent actions.

- **Appearance:** Dark outline with dark text

### `btn-ghost`

A subtle, light button. Use for tertiary actions or within cards.

- **Appearance:** Light gray background

### `btn-transparent`

A completely transparent button. Use for icon-only buttons or minimal UI.

- **Appearance:** No background or border

### `btn-danger`

For destructive actions like delete or remove.

- **Appearance:** Red outline with red text

### `btn-link`

A button styled as a link with underline.

- **Appearance:** Link color with underline

### `btn-loading`

Use when an action is in progress. Automatically includes disabled state.

- **Appearance:** Disabled primary button

## Best Practices

1. **Use `btn-cta`** for the most important action on a page
2. **Use `btn-primary`** for secondary important actions
3. **Use `btn-secondary`** for cancel or back actions
4. **Use `btn-danger`** only for destructive actions
5. **Use `btn-ghost` or `btn-transparent`** for less prominent actions

## Why Custom Classes?

CmAdmin's button classes:

- Ensure consistent sizing with `btn-sm` applied by default
- Include icon spacing utilities automatically
- Use the application's primary color variables
- Provide a unified look across all admin pages

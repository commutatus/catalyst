---
title: "UI"
sidebar_label: 🧩 UI
description: "Catalyst's scoped-Bootstrap styling approach, mixins and variables."
sidebar_position: 1
doc_type: guide
---

# UI

Catalyst uses **Bootstrap 6** (loaded from the `bootstrap` npm package and compiled with Dart Sass) as its CSS foundation, wrapped inside a `.catalyst` root class to ensure style isolation and prevent conflicts with the host application's styles.

**Design System:** [Catalyst Design System (Figma)](https://www.figma.com/design/YJpnOd589W7vQRnrgbFqFJ/CM-Admin---Design-System?node-id=7107-38569&t=Oi3PCol1zOd7br9t-0)

## Core Concept: Scoped Bootstrap

All Catalyst styles are scoped under the `.catalyst` class. When creating custom components, we use SCSS `@extend` to inherit Bootstrap classes while keeping them namespaced:

```scss
// Don't use Bootstrap classes directly in markup
<button class="btn btn-primary btn-sm">Click</button>

// Use Catalyst scoped classes
<button class="btn-cta">Click</button>
```

### How It Works

```scss
@import "../helpers/index.scss";

// Custom buttons composed from Bootstrap 6 variant + theme classes
.catalyst .btn-cta {
  @extend .btn-solid, .theme-primary, .btn-sm;
}

.catalyst .btn-primary {
  @extend .btn-outline, .theme-primary, .btn-sm;
}
```

This pattern:

- **Isolates styles** - Catalyst styles won't leak into the host app
- **Leverages Bootstrap** - Full access to Bootstrap's utility classes and components
- **Enables customization** - Override Bootstrap variables and add custom properties

## Bootstrap 6 notes for host applications

Catalyst uses Bootstrap 6 (`6.0.0-alpha.2`), having moved from Bootstrap 5. If your application adds its own views, styles or scripts to the admin panel, check the following. The full list of changes is in the [official migration guide](https://getbootstrap.com/docs/6.0/guides/migration/).

**What changed that affects your custom code:**

| Area           | Bootstrap 5                         | Bootstrap 6 (use this)                                                                                      |
| -------------- | ----------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| CSS build      | `sassc-rails`                       | Dart Sass via the [CSS bundler](../css-bundler.md)                                                          |
| Modals         | `.modal` + `data-bs-toggle="modal"` | `<dialog class="dialog">` + `data-bs-toggle="dialog"`                                                       |
| Dropdowns      | `.dropdown`/`.dropdown-item`        | `.menu`/`.menu-item` + `data-bs-toggle="menu"`                                                              |
| Offcanvas      | `.offcanvas`                        | `<dialog class="drawer">`                                                                                   |
| Form checks    | `.form-check`                       | `.check`, `.radio`, `.switch`                                                                               |
| Selects        | `.form-select`                      | `.form-control`                                                                                             |
| Text colors    | `.text-*`                           | `.fg-*`                                                                                                     |
| Color variants | `.alert-*`, `.bg-*`                 | `.theme-*`                                                                                                  |
| Responsive     | `col-md-6`                          | `md:col-6` (breakpoint is a prefix)                                                                         |
| Spacing scale  | `-2` `-3` `-4` `-5`                 | `-3` `-5` `-7` `-12`                                                                                        |
| JS API         | `Modal`, `Dropdown`, `Offcanvas`    | `bootstrap.Dialog`, `bootstrap.Menu`, `bootstrap.Drawer` — events `*.bs.dialog`, `*.bs.menu`, `*.bs.drawer` |

**Other things to know:**

- **Cascade layers:** Bootstrap 6 puts its CSS in `@layer`s and its utilities no longer use `!important`. Catalyst styles live in Bootstrap's `custom` layer. Unlayered CSS from your app beats every layered rule, including utilities such as `.d-none`.
- **CSS variables:** Compiled custom properties have no `--bs-` prefix (`--primary-base`, `--border-color`, `--fg-body`, …). Bootstrap's own component tokens (e.g. `--drawer-inset`) are declared outside its layers, so overriding them from a layer needs `!important`.
- **Alerts:** Every Catalyst alert (`alert_box`, flash and custom action banners, form errors, import notes, auth pages) is Bootstrap 6's `.alert.theme-<type>` component. The icon and content sit directly inside the alert: `.alert-banner-icon` and `.alert-banner-content`. The `.alert-banner-body` wrapper is gone, along with the custom styles for `.flag-alert`, `.custom-auth-alert` and `.password-error-alert`. Those classes stay on the markup as hooks, so restyle them in your app if you relied on the old look. Render `Catalyst::UI::Alert::Component` to get the same markup in custom views (see [Alerts](./alerts.md)).
- **Toasts:** Flash toasts (`toast_message`) and `window.toastMessage()` are Bootstrap 6's `.toast.theme-<type>` component, tinted like alerts: `flash[:success]` is `theme-success`, `flash[:alert]` is `theme-danger` and `flash[:notice]` is `theme-info`. The custom `.toast-success` and `.toast-danger` classes and their solid green and red backgrounds are gone, and the container is Bootstrap's `.toast-container` (`.ct-toast-container` stays as a hook). Render `Catalyst::UI::Toast::Component` to get the same markup in custom views. Pass `{ label, onClick }` as the third argument of `window.toastMessage()` to add a button such as **Undo**; the toast then stays for 6 seconds.
- **Custom action modals:** Bootstrap 5 size classes passed through `modal_configuration[:html_attrs]` (`modal-lg`, `modal-xl`, …) are mapped to their Dialog equivalents automatically.
- **Color mode:** Catalyst layouts set `data-bs-theme="light"`, because Bootstrap 6 otherwise follows the operating system's dark mode.
- **Grid gutters:** Rows space their columns with CSS `gap`. Columns have no gutter padding and rows have no negative margins. Keep using `.g-*`, `.gx-*` and `.gy-*` (not `.gap-*`), because they also feed the `col-*` width calculation. A fixed width on a column is now the width of its content, and `--gutter-x` / `--gutter-y` overrides need a unit (`0px`, not `0`), or `col-*` widths stop working.
- **Selects (combobox):** Picking an option fires `input` and then `change` on the combobox toggle, after Catalyst has copied the selection onto the hidden inputs, so a `change` listener can read the form directly. Listen for `change` rather than `change.bs.combobox`. Multiple selects still submit one hidden field per value, plus an empty one so that clearing every value is submitted too.
- **Removed tokens:** `--table-striped-bg`, `--table-active-bg`, `--table-hover-bg`, `--form-text-margin-top` and the `--navbar-toggler-*` tokens no longer exist. Use the `--table-*-bg-factor` tokens, a `.form-field` wrapper or the toggler's button tokens instead.
- **Color opacity utilities** are named `.bg-opacity-20`, `.fg-opacity-20`, `.border-opacity-20` and so on (was `.bg-20`).
- **Close buttons** use `var(--fg-body)` instead of the current text color. Set `--btn-close-color: currentcolor` on a close button that should follow its text color, or `data-bs-theme="dark"` on one that sits on a dark surface.

## File Structure

```
app/assets/stylesheets/catalyst/
├── helpers/
│   ├── _variable.scss    # Color, typography, spacing variables
│   ├── _mixins.scss      # Reusable mixins (flex, font, etc.)
│   ├── _typography.scss  # Typography utilities and classes
│   └── index.scss        # Exports all helpers
├── components/
│   ├── _buttons.scss
│   ├── _alerts.scss
│   ├── _modal.scss
│   └── ...
├── base/                 # Page-specific styles
└── dependency/
    └── bootstrap/        # Bootstrap source files
```

## Components

Catalyst renders its shared UI through [ViewComponents](https://viewcomponent.org) under `Catalyst::UI`. Use them in custom views to get the same markup and behaviour as the engine's own pages:

| Component                         | Page                              |
| --------------------------------- | --------------------------------- |
| `Catalyst::UI::Modal::Component`      | [Modals](./modals.md)             |
| `Catalyst::UI::Alert::Component`      | [Alerts](./alerts.md)             |
| `Catalyst::UI::Drawer::Component`     | [Drawers](./drawers.md)           |
| `Catalyst::UI::EmptyState::Component` | [Empty states](./empty-states.md) |

Run the feature app and open `/lookbook` to try each component with live previews.

## Related

- [Modals](./modals.md)
- [Alerts](./alerts.md)
- [Drawers](./drawers.md)
- [Empty states](./empty-states.md)
- [Mixins](./mixins.md)
- [Variables](./variables.md)
- [CSS bundler](../css-bundler.md)

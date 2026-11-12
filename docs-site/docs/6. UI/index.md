# UI Introduction

cm-admin uses **Bootstrap 6** (loaded from the `bootstrap` npm package and compiled with Dart Sass) as its CSS foundation, wrapped inside a `.cm-admin` root class to ensure style isolation and prevent conflicts with the host application's styles.

**Design System:** [CM-Admin Design System (Figma)](https://www.figma.com/design/YJpnOd589W7vQRnrgbFqFJ/CM-Admin---Design-System?node-id=7107-38569&t=Oi3PCol1zOd7br9t-0)

---

## Core Concept: Scoped Bootstrap

All cm-admin styles are scoped under the `.cm-admin` class. When creating custom components, we use SCSS `@extend` to inherit Bootstrap classes while keeping them namespaced:

```scss
// Don't use Bootstrap classes directly in markup
<button class="btn btn-primary btn-sm">Click</button>

// Use cm-admin scoped classes
<button class="btn-cta">Click</button>
```

### How It Works

```scss
@import "../helpers/index.scss";

// Custom buttons composed from Bootstrap 6 variant + theme classes
.cm-admin .btn-cta {
  @extend .btn-solid, .theme-primary, .btn-sm;
}

.cm-admin .btn-primary {
  @extend .btn-outline, .theme-primary, .btn-sm;
}
```

This pattern:

- **Isolates styles** - cm-admin styles won't leak into the host app
- **Leverages Bootstrap** - Full access to Bootstrap's utility classes and components
- **Enables customization** - Override Bootstrap variables and add custom properties

---

## Bootstrap 6 notes for host applications

cm-admin moved from Bootstrap 5 to Bootstrap 6 (`6.0.0-alpha.1`). If your application adds its own views, styles or scripts to the admin panel, check the following. The full list of changes is in the [official migration guide](https://getbootstrap.com/docs/6.0/guides/migration/).

- **CSS build:** Bootstrap 6 needs Dart Sass, so cm-admin's stylesheets must be built with the [CSS bundler](../3.%20Features/CssBundler.md) (`rake cm_admin:scss:build`, run automatically by `assets:precompile`). They can no longer be compiled by `sassc-rails`.
- **Cascade layers:** Bootstrap 6 puts its CSS in `@layer`s and its utilities no longer use `!important`. cm-admin styles live in Bootstrap's `custom` layer. Unlayered CSS from your app beats every layered rule, including utilities such as `.d-none`.
- **CSS variables:** Compiled from Sass, Bootstrap 6 custom properties have no `--bs-` prefix (`--primary-base`, `--border-color`, `--fg-body`, …). Bootstrap's own component tokens (e.g. `--drawer-inset`) are declared outside its layers, so overriding them from a layer needs `!important`.
- **Markup:** Use the Bootstrap 6 component markup in custom views: `<dialog class="dialog">` with `data-bs-toggle="dialog"` instead of modals, `.menu`/`.menu-item` with `data-bs-toggle="menu"` instead of dropdowns, `<dialog class="drawer">` instead of offcanvas, `.check`/`.radio`/`.switch` instead of `.form-check`, `.form-control` instead of `.form-select`, `.fg-*` instead of `.text-*` colors, `.theme-*` instead of `.alert-*`/`.bg-*` variants, and prefix responsive classes (`md:col-6` instead of `col-md-6`). The spacing scale changed too: v5 `-2`, `-3`, `-4`, `-5` are v6 `-3`, `-5`, `-7`, `-12`.
- **JavaScript:** Bootstrap is pinned to its ESM bundle (`bootstrap.bundle.min.js`, which includes Floating UI). Use `bootstrap.Dialog`, `bootstrap.Menu` and `bootstrap.Drawer` instead of `Modal`, `Dropdown` and `Offcanvas`, and listen for `*.bs.dialog`, `*.bs.menu` and `*.bs.drawer` events.
- **Alerts:** Every cm-admin alert (`alert_box`, flash and custom action banners, form errors, import notes, auth pages) is Bootstrap 6's alert component, `.alert.theme-<type>`, and takes its colours from Bootstrap. The icon and content sit directly inside the alert: `.alert-banner-icon` and `.alert-banner-content` (`.alert-heading` plus `.alert-banner-text`). The `.alert-banner-body` wrapper is gone, along with the custom styles for `.flag-alert`, `.custom-auth-alert` and `.password-error-alert`. Those classes stay on the markup as hooks, so restyle them in your app if you relied on the old look. Render `CmAdmin::UI::Alert::Component` to get the same markup in custom views.
- **Custom action modals:** Bootstrap 5 size classes passed through `modal_configuration[:html_attrs]` (`modal-lg`, `modal-xl`, …) are mapped to their Dialog equivalents automatically.
- **Color mode:** cm-admin layouts set `data-bs-theme="light"`, because Bootstrap 6 otherwise follows the operating system's dark mode.

---

## File Structure

```
app/assets/stylesheets/cm_admin/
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

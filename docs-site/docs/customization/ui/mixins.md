---
title: "Mixins"
sidebar_label: 🌀 Mixins
description: "SCSS mixins and utility classes Catalyst provides for layout, truncation and typography."
sidebar_position: 2
doc_type: helper
---

# Mixins

SCSS mixins and utility classes Catalyst provides for layout, typography and truncation. They live in `helpers/_mixins.scss` and `helpers/_typography.scss` — import both with:

```scss
@import "../helpers/index.scss";
```

## `flex`

Shorthand for flexbox layouts.

```scss
@mixin flex($direction: row, $justify: normal, $align: normal, $wrap: nowrap);
```

```scss
.my-container {
  @include flex($justify: center, $align: center);
}

.my-column {
  @include flex($direction: column, $justify: space-between);
}
```

## `font`

Apply font size, weight and colour in one call.

```scss
@mixin font($size: $t3-text, $color: $primary-text-clr, $weight: normal);
```

```scss
.my-label {
  @include font($size: $t4-text, $color: $ink-lighter-clr, $weight: bold);
}
```

## `typography`

The full typography mixin — size (a unitless number, rendered as px), named weight, colour, line height and family.

```scss
@mixin typography(
  $size: 14,
  $weight: "regular",
  $color: $primary-text-clr,
  $line-height: 1.5,
  $family: $primary-font
);
```

```scss
.field-label {
  @include typography(14, "bold", $primary-text-clr);
}

.section-heading {
  @include typography(16, "bold");
}
```

`$weight` is a key from the `$font-weight` map: `"regular"`, `"medium"`, `"bold"` or `"bolder"`.

## `text-truncate`

Truncate text with an ellipsis — one line, or a fixed number of lines.

```scss
@mixin text-truncate($lines: 1);
```

```scss
.truncate-single {
  @include text-truncate(1);
}
.truncate-multi {
  @include text-truncate(3);
}
```

## `transition-linear`

Standard `all 0.2s linear` transition for hover effects.

```scss
.my-button {
  @include transition-linear;

  &:hover {
    background: $brand-hover-color;
  }
}
```

## `white-rgba`

White background with adjustable opacity — used for overlay-style panels.

```scss
@mixin white-rgba($opacity: 0.3);
```

## `shade-color`

A Sass **function** (not a mixin) that darkens a colour by mixing in black — kept for compatibility because Bootstrap 6 removed it.

```scss
border-color: shade-color($brand-color, 20%);
```

## Utility classes

Generated in `helpers/_typography.scss`, all `!important`.

| Group           | Classes                                                                      |
| --------------- | ---------------------------------------------------------------------------- |
| Font size       | `.fs-12` … `.fs-24` and `.f12` … `.f24` (12, 14, 16, 18, 20, 24px)           |
| Font weight     | `.fw-regular` `.fw-medium` `.fw-bold` `.fw-bolder`, legacy `.bold` `.bolder` |
| Line height     | `.lh-tight` (1.2) `.lh-normal` (1.5) `.lh-relaxed` (1.75) `.lh-loose` (2)    |
| Text alignment  | `.text-left` `.text-center` `.text-right` `.text-justify`                    |
| Text transform  | `.text-uppercase` `.text-lowercase` `.text-capitalize` `.text-none`          |
| Text decoration | `.text-underline` `.text-overline` `.text-line-through` `.text-none`         |
| Truncation      | `.text-truncate` `.text-truncate-2` `.text-truncate-3`                       |

## Creating new components

When adding new components, follow this pattern:

```scss
// 1. Import helpers
@import "../helpers/index.scss";

// 2. Scope under .catalyst
.catalyst .my-component {
  // 3. Extend Bootstrap classes
  @extend .d-flex, .align-items-center;

  // 4. Use Catalyst variables
  background: $grey-lightest-clr;
  border-radius: $radius-4;

  // 5. Use mixins for common patterns
  @include font($size: $t4-text, $color: $primary-text-clr);

  padding: 16px;

  &:hover {
    @include transition-linear;
    background: $grey-lighter-clr;
  }
}
```

### Example: custom alert

```scss
@import "../helpers/index";

.catalyst .alert {
  @extend .alert-dismissible, .d-flex, .align-items-center;
}

.flag-alert {
  max-width: 752px;
  padding: 24px;
  background: $red-lightest-clr;
  border-radius: $radius-4;

  .alert-header {
    @include font($size: $t6-text, $color: $red-regular-clr, $weight: bold);
    text-transform: uppercase;
  }

  .alert-body {
    margin-top: 16px;

    .body-title {
      @include font($size: $t4-text, $color: $primary-text-clr, $weight: bold);
    }
  }
}
```

## Best practices

1. **Always scope under `.catalyst`** — prevents style leakage into the host app
2. **Use `@extend` for Bootstrap classes** — keeps markup clean
3. **Prefer variables over hardcoded values** — ensures consistency
4. **Use mixins for repeated patterns** — reduces code duplication

## Related

- [UI](./index.md)
- [Variables](./variables.md)

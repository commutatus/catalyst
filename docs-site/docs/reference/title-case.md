---
title: Title Case Check
sidebar_label: 🔠 Title Case Check
description: The Catalyst/TitleCase cop keeps section titles, page titles, display names, labels and headers in Title Case.
sidebar_position: 3
---

# Title Case Check

The `Catalyst/TitleCase` RuboCop cop flags hand-written titles that aren't in Title Case and fixes them for you, in the editor, in the pre-commit hook (`standardrb --fix`) and in CI.

## Quick Example

```ruby
# Before
section "Location details" do
  field :api_token, label: "Api token"
end

# After `standardrb --fix`
section "Location Details" do
  field :api_token, label: "API Token"
end
```

## What It Checks

| DSL call | Checked |
| --- | --- |
| `section`, `nested_form_section` | The title |
| `page_title "..."`, `display_name "..."` | The text |
| `index`, `show`, `new`, `edit`, `destroy`, `dashboard`, `custom_action`, `bulk_action`, `importable`, `sort`, `filter` | `page_title:` and `display_name:` |
| `column`, `field`, `form_field` | `label:` and `header:` |

Only plain strings are checked. Symbols (`page_title: :name`), interpolated strings and I18n keys (`"admin.sections.location"`) are skipped.

## Rules

- Every word starts with a capital letter, and the rest of the word is left as written.
- Short words (`a an and as at but by for in nor of on or per the to via vs`) stay lowercase unless they are the first or last word: `Life in the Neighborhood`.
- Acronyms are written in capitals: `ID URL API OTP PDF CSV SMS GST PAN UPI SKU FAQ SEO HTML JSON iOS`, plus their plurals (`IDs`).
- Units (`sq ft kg g km m cm mm ml l hr hrs min mins sec secs`) are always lowercase: `Area (sq ft)`.
- Words with a capital after the first letter (`eBay`, `iPhone`) keep their casing.
- Only the first part of a hyphenated word is capitalized: `Follow-up Details`.

When you don't pass `label:`, the default label built from the field name gets the same acronyms: `api_token` is labelled `API Token`.

## Recipes

### Add Your Own Acronyms

With Standard, pass them to the plugin in `.standard.yml`:

```yaml
plugins:
  - rubocop-catalyst:
      require_path: rubocop-catalyst
      plugin_class_name: RuboCop::Cop::Catalyst::Plugin
      title_case_acronyms: [DRE, KYC]
```

With plain RuboCop, set them in `.rubocop.yml`:

```yaml
Catalyst/TitleCase:
  Acronyms: [DRE, KYC]
```

### Keep a Title As Written

```ruby
section "npm Packages" do # rubocop:disable Catalyst/TitleCase
  field :package_name
end
```

### Fix an Existing App

```bash
bundle exec standardrb --fix app/models
```

## Related

- [DSL Reference](./dsl-methods.md)

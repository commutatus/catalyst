---
title: Status Badges
sidebar_label: 🏷️ Status Badges
description: Show enum and state values as coloured badges with the ct-badge-* classes.
sidebar_position: 6
---

# Status Badges

The `:badge` field type renders a value as a coloured badge. Map each value to a `ct-badge-*` class with `badge_class`.

## Quick example

```ruby
column :status, field_type: :badge, badge_class: { approved: "ct-badge-green", draft: "ct-badge-yellow", rejected: "ct-badge-red" }
field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR,
               badge_helper_texts: { rejected: "Check rejection reason" }
```

`badge_helper_texts` adds a tooltip icon next to the badge for the given values.

:::note
The `:tag` field type and `tag_class` option were renamed to `:badge` and `badge_class` in v8.0.0. Using `:tag` raises an error at boot. See the [v8.0.0 upgrade guide](../upgrading/v8.0.0.md).
:::

## Options

| Class             | Preview                                                                                                                                       | Use Case Example                   |
| ----------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- |
| `ct-badge-blue`   | <span style={{background:'#e7f1ff', color:'#084298', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Active, In Progress, Enabled       |
| `ct-badge-yellow` | <span style={{background:'#fff3cd', color:'#997404', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Pending, Awaiting, Draft           |
| `ct-badge-orange` | <span style={{background:'#ffe5d0', color:'#984c0c', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | On Hold, Needs Review, Processing  |
| `ct-badge-purple` | <span style={{background:'#e0cffc', color:'#3d0a91', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Scheduled, Queued, Resolved        |
| `ct-badge-cyan`   | <span style={{background:'#cff4fc', color:'#087990', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Info, Beta, Staging                |
| `ct-badge-green`  | <span style={{background:'#d1e7dd', color:'#0f5132', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Completed, Approved, Verified      |
| `ct-badge-gray`   | <span style={{background:'#dee2e6', color:'#495057', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Inactive, Archived, Unknown        |
| `ct-badge-red`    | <span style={{background:'#f8d7da', color:'#842029', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Rejected, Failed, Blocked, Deleted |

## Removed aliases

The following old class names are **no longer supported**: they have no styles, and `field` raises an error at boot if `badge_class` uses them. Replace them with the Catalyst equivalents:

| Removed                 | Use Instead       |
| ----------------------- | ----------------- |
| `active` / `active-one` | `ct-badge-blue`   |
| `active-two`            | `ct-badge-yellow` |
| `active-three`          | `ct-badge-orange` |
| `active-four`           | `ct-badge-purple` |
| `active-five`           | `ct-badge-cyan`   |
| `completed`             | `ct-badge-green`  |
| `neutral`               | `ct-badge-gray`   |
| `danger`                | `ct-badge-red`    |

:::warning
Bootstrap badge color classes (`bg-success`, `bg-warning`, `bg-danger`, `bg-secondary`) are **not supported** as badge classes. Always use `ct-badge-*` Catalyst Tags.
:::

## Choosing a colour

1. **Use `ct-badge-green`** for positive terminal states (approved, verified, done)
2. **Use `ct-badge-red`** for negative terminal states (rejected, failed, blocked)
3. **Use `ct-badge-gray`** for inactive or non-significant states (archived, unknown)
4. **Use `ct-badge-blue`** for currently live or enabled items
5. **Use `ct-badge-yellow`** for items awaiting action (pending, draft)
6. **Use `ct-badge-orange` through `ct-badge-cyan`** to differentiate multiple intermediate states when two or more non-red/green statuses exist
7. **Never use Bootstrap badge color classes** — they are not equivalent and will produce inconsistent styling

## Recipes

### Add a tooltip explaining a state

`badge_helper_texts` maps values to tooltip text shown on an icon next to the badge:

```ruby
field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR,
               badge_helper_texts: { rejected: "Check rejection reason" }
```

## Related

- [Columns](./columns.md) and [Show fields](./show-fields.md)
- [UI variables](../customization/ui/variables.md)

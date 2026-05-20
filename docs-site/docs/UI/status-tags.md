# Status Tags

## Overview

CmAdmin provides a set of Catalyst Tag classes used to display enum or state values with a colored badge. These are rendered via the `:tag` field type and are controlled using the `tag_class` option.

All tag classes use a `cm-tag-` prefix (Catalyst Tag) to avoid conflicts with generic CSS utility classes.

## Available Tag Classes

| Class           | Preview                                                                                                                                       | Use Case Example                   |
| --------------- | --------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------- |
| `cm-tag-blue`   | <span style={{background:'#e7f1ff', color:'#084298', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Active, In Progress, Enabled       |
| `cm-tag-yellow` | <span style={{background:'#fff3cd', color:'#997404', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Pending, Awaiting, Draft           |
| `cm-tag-orange` | <span style={{background:'#ffe5d0', color:'#984c0c', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | On Hold, Needs Review, Processing  |
| `cm-tag-purple` | <span style={{background:'#e0cffc', color:'#3d0a91', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Scheduled, Queued, Resolved        |
| `cm-tag-teal`   | <span style={{background:'#cff4fc', color:'#087990', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Info, Beta, Staging                |
| `cm-tag-green`  | <span style={{background:'#d1e7dd', color:'#0f5132', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Completed, Approved, Verified      |
| `cm-tag-gray`   | <span style={{background:'#dee2e6', color:'#495057', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Inactive, Archived, Unknown        |
| `cm-tag-red`    | <span style={{background:'#f8d7da', color:'#842029', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Rejected, Failed, Blocked, Deleted |

## Deprecated Aliases

The following old class names still work but are **deprecated**. Use the Catalyst equivalents for all new code:

| Deprecated              | Use Instead     |
| ----------------------- | --------------- |
| `active` / `active-one` | `cm-tag-blue`   |
| `active-two`            | `cm-tag-yellow` |
| `active-three`          | `cm-tag-orange` |
| `active-four`           | `cm-tag-purple` |
| `active-five`           | `cm-tag-teal`   |
| `completed`             | `cm-tag-green`  |
| `neutral`               | `cm-tag-gray`   |
| `danger`                | `cm-tag-red`    |

:::warning
Bootstrap badge color classes (`bg-success`, `bg-warning`, `bg-danger`, `bg-secondary`) are **not supported** as tag classes. Always use `cm-tag-*` Catalyst Tags.
:::

## Best Practices

1. **Use `cm-tag-green`** for positive terminal states (approved, verified, done)
2. **Use `cm-tag-red`** for negative terminal states (rejected, failed, blocked)
3. **Use `cm-tag-gray`** for inactive or non-significant states (archived, unknown)
4. **Use `cm-tag-blue`** for currently live or enabled items
5. **Use `cm-tag-yellow`** for items awaiting action (pending, draft)
6. **Use `cm-tag-orange` through `cm-tag-teal`** to differentiate multiple intermediate states when two or more non-red/green statuses exist
7. **Never use Bootstrap badge color classes** — they are not equivalent and will produce inconsistent styling

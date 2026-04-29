# Status Tags

## Overview

CmAdmin provides a set of custom status tag classes used to display enum or state values with a colored badge. These are rendered via the `:tag` field type and are controlled using the `tag_class` option.

## Available Tag Classes

| Class          | Preview | Use Case Example                    |
| -------------- | ------- | ----------------------------------- |
| `active-one`   | <span style={{background:'#e7f1ff', color:'#084298', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Active, In Progress, Enabled        |
| `active-two`   | <span style={{background:'#fff3cd', color:'#997404', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Pending, Awaiting, Draft            |
| `active-three` | <span style={{background:'#ffe5d0', color:'#984c0c', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | On Hold, Needs Review               |
| `active-four`  | <span style={{background:'#e0cffc', color:'#3d0a91', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Scheduled, Queued                   |
| `active-five`  | <span style={{background:'#cff4fc', color:'#087990', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Info, Processing                    |
| `completed`    | <span style={{background:'#d1e7dd', color:'#0f5132', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Completed, Approved, Verified       |
| `neutral`      | <span style={{background:'#dee2e6', color:'#495057', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Inactive, Archived, Unknown         |
| `danger`       | <span style={{background:'#f8d7da', color:'#842029', padding:'4px 8px', borderRadius:'4px', fontSize:'12px', fontWeight:'500'}}>Sample</span> | Rejected, Failed, Blocked, Deleted  |

:::note
`active` is an alias for `active-one` and produces the same blue styling. Prefer `active-one` for new usage to keep things explicit.
:::

## Best Practices

1. **Use `completed`** for positive terminal states (approved, verified, done)
2. **Use `danger`** for negative terminal states (rejected, failed, blocked)
3. **Use `neutral`** for inactive or non-significant states (archived, unknown)
4. **Use `active-one`** for currently live or enabled items
5. **Use `active-two`** for items awaiting action (pending, draft)
6. **Use `active-three` through `active-five`** to differentiate multiple intermediate states when two or more non-red/green statuses exist
7. **Avoid mixing Bootstrap badge color classes** (`success`, `warning`, etc.) with these custom classes — they are not equivalent and will produce inconsistent styling

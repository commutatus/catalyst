---
title: Hotwire
sidebar_label: 🔥 Hotwire
description: Turbo navigation issues to watch for when customising Catalyst with Hotwire.
sidebar_position: 3
---

# Hotwire

Catalyst views load inside Turbo frames. Two attributes cover almost every issue you hit when adding custom links or forms.

## Links inside Turbo Frames

Links inside a Turbo Frame navigate within the frame instead of loading the full page. Add `data: { turbo_frame: "_top" }` to links that should break out:

```ruby
link_to "View details", some_path, data: { turbo_frame: "_top" }
```

Catalyst does this itself for record links rendered inside framed tables. If every link in a frame should break out, set `target="_top"` on the turbo-frame element instead.

## Forms and links that must reload the page

If a form or link does a full state change — sign in, password change, redirects outside the panel — opt out of Turbo entirely:

```ruby
form_tag('/update_password', data: { turbo: false }) do
link_to "Forgot Password?", reset_password_path, data: { turbo: false }
```

Without `turbo: false`, the response renders inside the current frame and page-level behaviour (redirects, flashes, head changes) can silently break.

## Related

- [UI](./ui/index.md)
- [Custom actions](../actions/custom-actions.md) — custom `partial` pages are the usual place these attributes are needed

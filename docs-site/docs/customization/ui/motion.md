---
title: "Motion"
sidebar_label: 🎞️ Motion
description: "Animate panels in and out with Catalyst's shared motion helper and the motion Stimulus controller."
sidebar_position: 4
doc_type: helper
---

# Motion

Catalyst animates panels that open and close (the Catalyst AI chat and the global search) with one shared helper, so every panel moves the same way. It is built on the mini `animate()` from [Motion](https://motion.dev), which runs on the browser's Web Animations API and is about 3 KB.

## Quick example

Toggle a panel from markup with the `motion` Stimulus controller:

```slim
div[data-controller="motion" data-motion-preset-value="slide-down"]
  button.btn.btn-ghost[type="button" data-action="motion#toggle"] Details
  div[data-motion-target="content" hidden]
    | Shown and hidden with a slide.
```

Or call the helper from your own controller:

```js
import { enter, leave } from "catalyst/utils/motion";

open() {
  this.panelTarget.hidden = false;
  enter(this.panelTarget, "pop");
}

async close() {
  if (await leave(this.panelTarget, "pop")) this.panelTarget.hidden = true;
}
```

## The helper

`catalyst/utils/motion` exports:

| Export                                | What it does                                                                                                                                                       |
| ------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `enter(element, preset, options)`     | Animates the element from the preset's hidden state to its own styles. Show the element (remove `hidden`, add your open class) before calling it.                  |
| `leave(element, preset, options)`     | Animates the element to the preset's hidden state. Resolves to `true` when it finished, so you can hide the element, or `false` when a later call interrupted it.   |
| `presets`                             | The named presets below.                                                                                                                                           |
| `prefersReducedMotion()`              | Whether the user asked their system to reduce motion.                                                                                                             |

`preset` is a name from the table below or your own hidden state, such as `{ opacity: 0, transform: "translateX(24px)" }`. `options` are passed to Motion's [`animate()`](https://motion.dev/docs/animate), for example `{ duration: 0.3 }`. Opening defaults to 0.2s with an ease-out curve; closing to 0.15s with an ease-in one.

### Presets

| Preset        | Hidden state                         | Good for                                   |
| ------------- | ------------------------------------ | ------------------------------------------ |
| `fade`        | Transparent                          | Anything (the default)                     |
| `pop`         | Transparent, 8px lower, scaled to 96% | Small floating panels and popovers         |
| `scale`       | Transparent, scaled to 96%           | Popovers and centred panels                |
| `slide-up`    | Transparent, 12px lower              | Panels that open upwards                   |
| `slide-down`  | Transparent, 12px higher             | Dropdown-style panels                      |
| `slide-left`  | Transparent, 12px to the right       | Panels that come in from the right         |
| `slide-right` | Transparent, 12px to the left        | Panels that come in from the left          |

Presets that scale grow from the element's `transform-origin`; set it in CSS to the corner the panel opens from, such as `transform-origin: bottom right`.

For a bigger or slower movement, pass your own hidden state and duration. The chat widget slides 48px:

```js
const PANEL_HIDDEN = { opacity: 0, transform: "translateY(48px)" };

enter(panel, PANEL_HIDDEN, { duration: 0.3 });
leave(panel, PANEL_HIDDEN, { duration: 0.2 });
```

### Interruptions and reduced motion

- **Interruptions.** Calling `enter` while an element is still leaving (or the other way round) starts from wherever the element is, so a panel reopened mid-close turns around smoothly. The interrupted `leave` resolves to `false`: don't hide the element then.
- **Reduced motion.** When `prefers-reduced-motion: reduce` is set, nothing animates: `enter` and `leave` resolve at once and the panel just appears or disappears.
- **Inline styles.** Animations write `opacity` and `transform` inline while they run and remove them when they finish, so your CSS applies again afterwards. Don't rely on inline `opacity` or `transform` on an element you animate.

## The `motion` controller

| Attribute                           | Purpose                                                                  |
| ----------------------------------- | ------------------------------------------------------------------------ |
| `data-controller="motion"`          | Attaches the controller.                                                 |
| `data-motion-preset-value`          | Preset name. Defaults to `fade`.                                         |
| `data-motion-target="content"`      | The element to show and hide. Without it, the controller's own element.  |
| `data-action="motion#toggle"`       | Toggles the content. `motion#show` and `motion#hide` are also available. |

The controller toggles the content's `hidden` attribute. If the content's CSS sets `display`, add `&[hidden] { display: none; }` so `hidden` still hides it.

## Bootstrap components

Bootstrap's drawers, dialogs (modals) and menus (dropdowns) already animate with their own CSS transitions and handle reduced motion. Don't animate them with this helper: the two animations would fight. Use it for Catalyst's own panels and anything you build.

Elements you animate shouldn't rely on `transform` for layout, such as `translateX(-50%)` to centre them: the animation replaces it while it runs. Centre with margins or flexbox instead, as the global search dialog does.

## Related

- [Mixins](./mixins.md)
- [Hotwire](../hotwire.md)
- [Catalyst AI](../../features/catalyst-ai.md)

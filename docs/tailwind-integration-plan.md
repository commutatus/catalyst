# Tailwind + Flowbite Integration Plan for cm-admin

> **Status**: Phase 2 in progress
> **Date**: June 25, 2026
> **Author**: Architecture discussion between Yogesh + Cascade AI
> **Related PRs**: #1298 (closed/superseded), #1332 (closed/superseded), #1349 (merged — Sass build infrastructure)

---

## Goal

Integrate Tailwind CSS v4 and Flowbite into cm-admin so that:

1. **Bootstrap and Tailwind coexist safely** — on the same page, zero conflicts
2. **Installing cm-admin in a host app is trivial** — `gem 'cm-admin'` and done
3. **Host apps can customize with Tailwind** — if they choose to
4. **Gradual migration** — eventually Tailwind replaces Bootstrap entirely

---

## Key Decisions

### No `flowbite-components` gem

The team rejected integrating the `flowbite-components` ViewComponent gem. Instead:

- Use **raw Flowbite library** (JS via importmap, theme tokens via CSS import)
- Style components with Tailwind utility classes directly — no Flowbite CSS plugin
- Build **custom ViewComponents** inside cm-admin as needed

### Deploy-time CSS build (not pre-compiled)

cm-admin compiles Tailwind CSS at **deploy time** via `assets:precompile`, same as Sass.
Host apps never manually run Tailwind CLI. Package manager is **yarn** (not npm).

---

## The Core Problem: Bootstrap + Tailwind Coexistence

### Problem 1: Class Name Collisions

Bootstrap and Tailwind share ~20+ class names: `container`, `hidden`, `visible`, `border`,
`rounded`, `shadow`, `lead`, `clearfix`, etc. When both stylesheets load on the same page,
whichever loads last wins — causing unpredictable visual breakage.

### Problem 2: Preflight (CSS Reset)

Tailwind's preflight resets all HTML elements: removes `h1`-`h6` margins, strips list styles,
resets link colors, sets `box-sizing: border-box` on everything. If applied globally, this
**destroys** Bootstrap's base styling.

### Why Previous PRs Failed

PRs #1298 and #1332 addressed "how to get Tailwind building" but not "how to prevent it
from breaking Bootstrap":

| Issue               | PR #1298                                                                    | PR #1332                                                                                     |
| ------------------- | --------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------- |
| Class collision     | Unaddressed                                                                 | Unaddressed                                                                                  |
| Preflight conflict  | Unaddressed                                                                 | Removed preflight entirely (breaks Flowbite components that expect it)                       |
| Host app DX         | Hard dep on `tailwindcss-rails`                                             | Requires host to run `cd ../cm-admin && npx @tailwindcss/cli` — breaks in production deploys |
| Flowbite JS         | Vendored wrong file (`flowbite.esm.js` uses `load` event, not `turbo:load`) | Same vendored file from PR #1298 base branch                                                 |
| Flowbite CSS        | CDN `@import url()` — loads all 300KB                                       | Imports full `flowbite.min.css` into a CSS layer                                             |
| Conditional loading | `params[:ui] == 'v2'` to toggle                                             | Same                                                                                         |

---

## The Solution: Prefix + Scoped Preflight

Two Tailwind v4 mechanisms, used together, provide **perfect isolation**.

### Mechanism 1: `prefix(tw)` — Prevents Class Name Collisions

```css
@import "tailwindcss/theme" layer(theme) prefix(tw);
@import "tailwindcss/utilities" layer(utilities);
```

This generates `tw:flex`, `tw:p-4`, `tw:bg-blue-500` instead of `flex`, `p-4`, `bg-blue-500`.

- Zero collision with Bootstrap's `container`, `border`, `rounded`, etc.
- Tailwind IntelliSense supports custom prefixes
- Temporary — remove the prefix once Bootstrap is fully gone

In templates:

```slim
/ Tailwind classes use tw: prefix
.tw:flex.tw:items-center.tw:gap-4
  button.tw:px-4.tw:py-2.tw:bg-blue-600.tw:text-white.tw:rounded-lg
    | Save
```

### Mechanism 2: `tailwindcss-scoped-preflight` — Prevents Reset Conflicts

```css
@plugin "tailwindcss-scoped-preflight" {
  isolation-strategy: inside;
  selector: [data-twp];
}
```

Preflight only applies inside elements with `data-twp`. Bootstrap's base styles remain
completely untouched outside that boundary.

```slim
/ Tailwind-powered component — preflight applies inside
div[data-twp]
  button.tw:px-4.tw:py-2.tw:bg-blue-600.tw:text-white
    | Flowbite Button

/ Bootstrap-powered component — completely unaffected
button.btn.btn-primary
  | Bootstrap Button
```

### Why Not Remove Preflight Entirely?

Flowbite components are **designed with preflight assumptions**. A Flowbite toggle, modal,
or dropdown without preflight will have inconsistent padding, margins, and font sizing.
Scoping preflight to `[data-twp]` containers gives Flowbite components their expected
baseline while protecting Bootstrap.

### Why Not Shadow DOM?

Shadow DOM provides true style encapsulation but is incompatible with:

- Turbo (events don't bubble correctly across shadow boundaries)
- Stimulus (controller connections break)
- jQuery (selectors can't cross shadow boundaries)
- Flowbite JS (can't find target elements across shadow roots)
- Server-rendered ViewComponents (need JS custom elements to attach shadow roots)

**Verdict: Not feasible for this codebase.**

---

## Architecture

### File Structure (new files in cm-admin)

```
cm-admin/
├── app/
│   ├── assets/
│   │   ├── builds/                       ← gitignored, generated at deploy time
│   │   │   └── cm_admin/
│   │   │       ├── cm_admin.css           ← existing (from Sass)
│   │   │       └── tailwind.css           ← new (from Tailwind CLI)
│   │   └── tailwind/
│   │       └── cm_admin/
│   │           └── application.css        ← Tailwind source (input for compilation)
│   └── components/
│       └── cm_admin/                      ← custom ViewComponents (future)
├── config/
│   └── importmap.rb                       ← add Flowbite JS pin
├── lib/
│   ├── tasks/
│   │   ├── cm_admin_css.rake              ← existing Sass build (PR #1349)
│   │   └── cm_admin_tailwindcss.rake      ← new Tailwind build
│   └── cm_admin_css_bundler.rb            ← existing (PR #1349)
└── package.json                           ← existing + add tailwindcss, flowbite, scoped-preflight
```

### Tailwind Source File

`app/assets/tailwind/cm_admin/application.css`:

```css
@layer theme, base, components, utilities;
@import "tailwindcss/theme.css" layer(theme) prefix(tw);
@import "tailwindcss/utilities.css" layer(utilities) prefix(tw);
@import "flowbite/src/themes/default";
@plugin "tailwindcss-scoped-preflight" {
  isolation-strategy: inside;
  selector: [data-twp];
}
@source "../../views/**/*.html.slim";
@source "../../views/**/*.html.erb";
@source "../../components/**/*.rb";
@source "../../components/**/*.html.slim";
```

**Important notes:**

- `prefix(tw)` must be on **both** theme and utilities imports (per official docs)
- `@layer` declaration is required when using split imports
- Use `.css` extension (`tailwindcss/theme.css`, not `tailwindcss/theme`)
- **No `@plugin "flowbite/plugin"`** — it emits global form resets that break Bootstrap (see below)

### Flowbite JS

In `config/importmap.rb`:

```ruby
pin "flowbite", to: "https://cdn.jsdelivr.net/npm/flowbite@4.0.2/dist/flowbite.turbo.min.js"
```

In `app/assets/javascripts/cm_admin/application.js`:

```js
import "flowbite";
```

**Critical**: Use `flowbite.turbo.min.js`, NOT `flowbite.esm.js`. The turbo build uses
`turbo:load` event listeners instead of `load`, which is required for Turbo-driven
navigation in cm-admin.

### Layout

In `app/views/layouts/cm_admin.html.slim`, add one stylesheet tag:

```slim
= stylesheet_link_tag 'cm_admin/cm_admin', media: 'all', 'data-turbo-track': 'reload'
= stylesheet_link_tag 'cm_admin/tailwind', media: 'all', 'data-turbo-track': 'reload'
= stylesheet_link_tag 'cm_admin/custom', media: 'all', 'data-turbo-track': 'reload'
```

Both stylesheets load on every page. No conditional `params[:ui]` switching needed —
the prefix prevents any conflict.

### Build Pipeline (builds at deploy time — same as Sass)

PR #1349 already established the pattern: npm dependencies in `package.json`, rake tasks
that run at deploy via `assets:precompile`. The Tailwind build follows the exact same
pattern.

`package.json` (extend the existing one from PR #1349):

```json
{
  "name": "cm-admin",
  "private": true,
  "scripts": {
    "build:css": "sass ${BUILD_COMMAND}",
    "watch:css": "sass ${BUILD_COMMAND} --watch",
    "build:tailwind": "npx @tailwindcss/cli -i ${TW_INPUT} -o ${TW_OUTPUT} --minify",
    "watch:tailwind": "npx @tailwindcss/cli -i ${TW_INPUT} -o ${TW_OUTPUT} --watch"
  },
  "dependencies": {
    "sass": "^1.77.0",
    "tailwindcss": "^4.2.4",
    "@tailwindcss/cli": "^4.2.4",
    "flowbite": "^4.0.1",
    "tailwindcss-scoped-preflight": "^4.0.6"
  }
}
```

Rake tasks (new file, mirrors existing `cm_admin_css.rake` pattern):

```ruby
# lib/tasks/cm_admin_tailwindcss.rake
namespace :cm_admin do
  namespace :tailwindcss do
    desc "Build cm-admin Tailwind CSS"
    task build: :environment do
      engine_root = CmAdmin::Engine.root
      input = engine_root.join("app/assets/tailwind/cm_admin/application.css")
      output = Rails.root.join("app/assets/builds/cm_admin/tailwind.css")
      FileUtils.mkdir_p(output.dirname)
      Dir.chdir(engine_root) do
        system("npx", "@tailwindcss/cli", "-i", input.to_s, "-o", output.to_s, "--minify") ||
          abort("cm-admin: Tailwind CSS build failed")
      end
    end

    desc "Watch and rebuild cm-admin Tailwind CSS"
    task watch: :environment do
      engine_root = CmAdmin::Engine.root
      input = engine_root.join("app/assets/tailwind/cm_admin/application.css")
      output = Rails.root.join("app/assets/builds/cm_admin/tailwind.css")
      FileUtils.mkdir_p(output.dirname)
      Dir.chdir(engine_root) do
        system("npx", "@tailwindcss/cli", "-i", input.to_s, "-o", output.to_s, "--watch")
      end
    end
  end
end

# Hook into assets:precompile alongside existing Sass build
Rake::Task["assets:precompile"].enhance(["cm_admin:tailwindcss:build"]) if Rake::Task.task_defined?("assets:precompile")
```

The compiled `tailwind.css` is **generated at deploy time** (same as Sass/Bootstrap).
It is gitignored — never committed. The `assets:precompile` hook ensures it's always
built fresh during deployment, just like `cm_admin.css` already is.

### Gemspec

**No new gem dependencies for Tailwind.** The gemspec does NOT add `tailwindcss-rails` or
`cssbundling-rails`. Tailwind is an npm dependency resolved via the existing `package.json`
(which host apps already run `npm install` for, since PR #1349 requires it for Sass).

The only new gem dependency needed is `view_component` (when ViewComponents are added):

```ruby
spec.add_dependency 'view_component', '>= 3.0'
```

---

## Host App Experience

### Basic Install (no customization)

```ruby
# Gemfile
gem 'cm-admin'
```

That's it. Both Sass (Bootstrap) and Tailwind CSS build automatically at deploy time
via `assets:precompile`. Flowbite JS loads via importmap. Everything works out of the box.

### With Tailwind Customization

For host apps that want to override ViewComponents or write custom Tailwind:

```ruby
# Gemfile
gem 'cm-admin'
gem 'tailwindcss-rails'  # only if customizing
```

```bash
rails g cm_admin:tailwind  # generator creates config with matching prefix
```

This generator creates the host app's `app/assets/tailwind/application.css`:

```css
@import "tailwindcss/theme" layer(theme) prefix(tw);
@import "tailwindcss/utilities" layer(utilities);
@source "../../../app/components/**/*.slim";
@source "../../../app/views/cm_admin/**/*.slim";
```

The host app uses the **same `tw:` prefix** so its custom classes are also isolated from
Bootstrap. The host app's Tailwind build only generates CSS for classes used in
its overrides — cm-admin's pre-compiled CSS handles all the base components.

### How Bridge Customizes cm-admin Today

Bridge customizes cm-admin through well-defined extension points:

1. **Ruby DSL** (`app/models/concerns/cm_admin/*.rb`) — columns, actions, forms, filters
2. **Custom JS** (`app/assets/javascripts/cm_admin/custom.js`) — page-specific behavior
3. **Custom CSS** (`app/assets/stylesheets/cm_admin/custom.css`) — minor style overrides
4. **Custom helpers** (`app/helpers/cm_admin/custom_helper.rb`) — select options, formatters

Bridge has zero overridden views (`app/views/cm_admin/` is empty) and no Tailwind.
All of these continue to work unchanged.

### ViewComponent Overrides (future)

ViewComponent uses Rails view resolver priority — host app templates win over gem templates:

```
# cm-admin ships:
app/components/cm_admin/data_table_component.html.slim

# Bridge can override the template:
app/components/cm_admin/data_table_component.html.slim  ← Bridge's version wins
```

If Bridge writes `tw:` classes in overridden templates, it needs its own Tailwind build
(see "With Tailwind Customization" above).

---

## Developer Workflow

### First Run (auto-build)

Add an initializer in `lib/cm_admin/engine.rb` that builds Tailwind CSS if the output file is missing. Devs clone, run `rails s`, styles work — zero manual steps.

```ruby
initializer "cm_admin.ensure_tailwind_css" do
  output = Rails.root.join("app/assets/builds/cm_admin/tailwind.css")
  unless output.exist?
    Rake::Task.task_defined?("cm_admin:tailwindcss:build") &&
      Rake::Task["cm_admin:tailwindcss:build"].invoke
  end
end
```

### Local Dev (watch mode via `bin/dev`)

Host apps add the watch task to their `Procfile.dev`:

```
web: bin/rails server
css: rake cm_admin:tailwindcss:watch
```

Then run `bin/dev` (uses `foreman` or `overmind`). Tailwind rebuilds on every file save — no separate terminal needed.

### Production Deploy

Already handled — `assets:precompile` hook runs `cm_admin:tailwindcss:build` automatically.

### Summary

| Scenario        | Mechanism                          | Manual steps |
| --------------- | ---------------------------------- | ------------ |
| First `rails s` | Initializer auto-builds if missing | None         |
| Ongoing dev     | `bin/dev` runs watch task          | None         |
| CI / deploy     | `assets:precompile` hook           | None         |

---

## Migration Path

### Phase 1: Integration ✅ Complete

- Add prefix + scoped preflight infrastructure ✅
- Add Tailwind build rake task (mirrors existing Sass pattern from PR #1349) ✅
- Add npm deps to existing `package.json` (tailwindcss, flowbite, scoped-preflight) ✅
- Pin Flowbite JS via importmap ✅
- Add `view_component ~> 3.21` to gemspec ✅
- Hook `cm_admin:tailwindcss:build` into `assets:precompile` ✅
- Add `cm_admin/tailwind.css` to precompile list and layout ✅

### Phase 2: New Components in Tailwind (in progress)

- New features use Tailwind `tw:` prefixed classes inside ViewComponents
- Wrap Tailwind sections in `[data-twp]` for scoped preflight
- Old Bootstrap pages remain untouched — both coexist on the same page

**ViewComponent conventions:**

- Gem: `view_component ~> 3.21` (v4 requires Rails >= 7.1)
- Structure: sidecar pattern — `.rb` at parent level, template in subdirectory

```
app/components/cm_admin/
├── badge_component.rb
└── badge_component/
    └── badge_component.html.erb
```

Templates use ERB (not Slim) so host apps can override them without needing `slim-rails`.

- `tw:` prefix on every Tailwind class — e.g. `tw:bg-brand-softer`
- Use Flowbite theme token classes (from `flowbite/src/themes/default`) — e.g. `tw:text-fg-brand-strong`
- No `@plugin "flowbite/plugin"` — style components explicitly with utility classes

### Phase 3: Gradual Migration

- Convert existing Bootstrap views to Tailwind one by one
- Each converted view switches from Bootstrap classes to `tw:` classes
- No big-bang rewrite needed

### Phase 4: Bootstrap Removal

- Remove Bootstrap CSS from the gem
- Remove `prefix(tw)` — classes become `flex` instead of `tw:flex`
- Remove `[data-twp]` wrappers — preflight applies globally
- Remove `tailwindcss-scoped-preflight` dependency
- Clean, pure Tailwind codebase

---

## Key Technical Notes

### Why No `@plugin "flowbite/plugin"`

The Flowbite plugin injects **global** base styles for forms, toggles, checkboxes, radios,
and range inputs. These use bare selectors (`[type="text"]`, `select`, `textarea`,
`[type="checkbox"]`, `.toggle-bg`) that **cannot be scoped** to `[data-twp]`. They will
override Bootstrap form styling on every page.

**What we use instead:**

- `flowbite/src/themes/default` — design tokens (CSS variables) only, harmless
- Tailwind utility classes (`tw:` prefix) — style Flowbite components directly in markup
- Flowbite JS (importmap) — handles interactivity (modals, dropdowns, tooltips) independently

Flowbite components are just utility classes + JS. No plugin CSS needed.

### Flowbite JS Works Without Plugin CSS

Flowbite's JS components (modals, dropdowns, tooltips, dismiss, collapse) work by toggling
classes/attributes and positioning via Popper. They don't depend on the CSS plugin.
Style the components with `tw:` utility classes directly.

### Slim Template Scanner

Tailwind v4's scanner has known issues with Slim templates — complex class strings in
attributes may not be detected. With the prefix approach, `tw:` prefixed classes are more
distinctive and easier for the scanner to find. If classes are still missed, add them to a
safelist file (but this should be rare).

### CSS Cascade Layers

The Tailwind CSS uses `@layer` declarations. CSS layers have lower specificity than
unlayered styles. Since Bootstrap's CSS is unlayered, Bootstrap styles will naturally
take precedence when both apply to the same element — which is the desired behavior
during the transition period.

### Output Size

The compiled `tailwind.css` will contain only classes actually used in cm-admin's
views, components, and helpers. With tree-shaking, this should be ~20-50KB (compared
to Flowbite's full 300KB CSS that PRs #1298/#1332 were loading).

### Relationship to PR #1349

PR #1349 (merged to main) established the CSS build infrastructure:

- `package.json` with npm scripts
- `CmAdminCssBundler` module
- Rake tasks hooked into `assets:precompile`
- `app/assets/builds/` as gitignored output directory

The Tailwind integration builds **on top of** this existing infrastructure. It follows
the same pattern — just a parallel build pipeline for Tailwind alongside Sass. PRs
#1298/#1332 were attempts to add Tailwind on this foundation but missed the CSS
isolation layer (prefix + scoped preflight).

---

## Rejected Approaches

| Approach                                  | Why Rejected                                                                                       |
| ----------------------------------------- | -------------------------------------------------------------------------------------------------- |
| **Shadow DOM**                            | Breaks Turbo, Stimulus, jQuery, Flowbite JS. Architectural rewrite needed.                         |
| **Per-route CSS switching**               | Doesn't allow mixed components on same page. Conditional `params[:ui]` is a maintenance nightmare. |
| **No prefix (PRs #1298/#1332)**           | Class collisions with Bootstrap. `hidden`, `border`, `rounded`, etc. break unpredictably.          |
| **Remove preflight entirely**             | Flowbite components need preflight to render correctly. Removing it causes spacing/sizing issues.  |
| **`flowbite-components` gem**             | Team decision — rejected in favor of raw Flowbite + custom ViewComponents.                         |
| **CDN imports for Flowbite CSS**          | Old approach, not tree-shaken, 300KB overhead. Use utility classes instead.                        |
| **`@plugin "flowbite/plugin"`**           | Emits global form resets on bare selectors — breaks Bootstrap forms. Cannot be scoped.             |
| **Vendored `flowbite.esm.js`**            | Uses `load` event (breaks Turbo). Bloats git. Use CDN pin to `flowbite.turbo.min.js`.              |
| **`tailwindcss-rails` as gem dependency** | Forces all host apps to install Tailwind binary even if unused.                                    |
| **`cssbundling-rails` as gem dependency** | Same problem + requires host app to run npm in gem directory.                                      |

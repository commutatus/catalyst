---
title: "CSS Bundler"
sidebar_label: 💅 CSS Bundler
description: "How cm-admin compiles Sass stylesheets, and how to add your app's CSS to the build."
sidebar_position: 2
---

# CSS Bundler

cm-admin compiles its Sass/SCSS stylesheets — and any host-app stylesheets you register — with the `CmAdminCssBundler` helper, which runs npm-based CSS builds.

## How it works

1. **Install dependencies** — runs `npm install` in the cm-admin engine directory
2. **Run the build script** — runs the npm script (`build:css`, `watch:css`)
3. **Compile** — Dart Sass compiles SCSS to CSS into `app/assets/builds/`

## Setup

### 1. Create `application.scss`

```scss
// app/assets/stylesheets/application.scss
```

- It must be a `.scss` file — this is the entry point, pull in other stylesheets with `@import`.
- Remove any Sprockets directives (`*= require_tree .`, `*= require_self`) from it and from `cm_admin/app/assets/stylesheets/cm_admin/custom.css`.

### 2. Remove `sassc-rails`

```ruby
# Gemfile — remove this line, then `bundle install`
gem 'sassc-rails'
```

### 3. Update `manifest.js`

```javascript
// app/assets/config/manifest.js

//= link_tree ../builds        // add
//= link_directory ../stylesheets .css   // remove
```

### 4. Create the builds directory and ignore its output

```bash
touch app/assets/builds/.keep
```

```gitignore title=".gitignore"
/app/assets/builds/*
!/app/assets/builds/.keep
```

:::warning
Required since Bootstrap 6
cm-admin uses Bootstrap 6, which can only be compiled with Dart Sass. cm-admin's stylesheets are therefore always built by this bundler; `sassc-rails` can't compile them. If your application still depends on `sassc-rails` for other stylesheets, set `config.assets.css_compressor = nil` in every non-development environment, otherwise libsass tries to re-compress the built CSS and fails on modern CSS syntax.
:::

## Custom layout CSS files

To compile extra host-app stylesheets alongside the cm-admin stylesheets (e.g. for a public-facing layout), register them with `layout_css_files`. Each entry is a path relative to `app/assets/stylesheets/` and compiles to `app/assets/builds/<basename>.css` with the same Sass flags and load paths as the core stylesheets.

```ruby
# config/initializers/cm_admin.rb
CmAdmin.configure do |config|
  config.layout_css_files = ['public.scss', 'layouts/embedded.scss']
end
```

| Source                                         | Output                           |
| ---------------------------------------------- | -------------------------------- |
| `app/assets/stylesheets/public.scss`           | `app/assets/builds/public.css`   |
| `app/assets/stylesheets/layouts/embedded.scss` | `app/assets/builds/embedded.css` |

The output name comes from the basename only, regardless of subdirectory depth.

## Stylesheet import paths

To `@import`/`@use` stylesheets shipped inside Ruby gems (e.g. `bootstrap`, `select2-rails`), register their stylesheet directories. Each entry is passed to the Sass compiler as a `--load-path`.

```ruby
# config/initializers/cm_admin.rb
CmAdmin.configure do |config|
  config.stylesheet_import_paths = [
    "#{Gem.loaded_specs['bootstrap'].full_gem_path}/assets/stylesheets",
    "#{Gem.loaded_specs['select2-rails'].full_gem_path}/vendor/assets/stylesheets"
  ]
end
```

Entries are plain paths — `assets/stylesheets`, not `--load-path=assets/stylesheets`.

## Rake commands

| Command               | What it does                                                                                          |
| --------------------- | ----------------------------------------------------------------------------------------------------- |
| `cm_admin:scss:build` | Compiles `cm_admin.css.scss`, `cm_session.css.scss` and `application.scss` into `app/assets/builds/`. |
| `cm_admin:scss:watch` | Recompiles automatically when source files change — use during development.                           |
| `assets:precompile`   | Runs the CSS build automatically, so production deploys always have fresh CSS.                        |
| `test:prepare`        | Runs the CSS build before tests; `bin/rails spec` and `bin/rails test` run it for you.                |

## File structure

```
your-app/
├── app/assets/
│   ├── builds/           # Compiled CSS output (generated)
│   │   ├── cm_admin/
│   │   │   ├── cm_admin.css
│   │   │   └── cm_session.css
│   │   └── application.css
```

## Troubleshooting

### Common Issues

**"npm install failed"**

- Ensure Node.js and npm are installed
- Check that the CM Admin engine directory exists and is accessible

**Compiled CSS not updating**

- Run `rake cm_admin:scss:build` manually to force rebuild
- Check file permissions in `app/assets/builds/`

## Related

- [Configuration](./configuration.md)
- [UI](./ui/index.md)

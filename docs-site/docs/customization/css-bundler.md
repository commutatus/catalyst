---
title: "CSS Bundler"
sidebar_label: 💅 CSS Bundler
description: "How Catalyst compiles Sass stylesheets, and how to add your app's CSS to the build."
sidebar_position: 2
---

# CSS Bundler

Catalyst compiles its Sass/SCSS stylesheets — and any host-app stylesheets you register — with the `Catalyst::CssBundler` helper, which runs npm-based CSS builds.

## How it works

1. **Install dependencies** — runs `npm install` in the Catalyst engine directory
2. **Run the build script** — runs the npm script (`build:css`, `watch:css`)
3. **Compile** — Dart Sass compiles SCSS to CSS into `app/assets/builds/`

## Setup

### 1. Create `application.scss`

```scss
// app/assets/stylesheets/application.scss
```

- Optional: skip it if your app doesn't use Sass, and only Catalyst's own stylesheets are built.
- It must be a `.scss` file — this is the entry point, pull in other stylesheets with `@import`.
- Remove any Sprockets directives (`*= require_tree .`, `*= require_self`) from it and from `app/assets/stylesheets/catalyst/custom.css`. They no longer do anything.

### 2. Remove Sprockets

Catalyst serves assets with [Propshaft](https://github.com/rails/propshaft), which it installs for you, so your `Gemfile` doesn't need it. Sprockets isn't supported: the app raises an error at boot if it is loaded.

To move an app from Sprockets, update Catalyst, leave the Sprockets gems in the `Gemfile`, and run the codemod:

```bash
bin/rails catalyst:propshaft           # dry run: lists the edits and the things to change by hand
DIFF=1 bin/rails catalyst:propshaft    # also prints a diff of every edited file
APPLY=1 bin/rails catalyst:propshaft   # writes the changes; needs a clean git status, or FORCE=1
```

Then run `bundle install` and `bin/rails assets:clobber`, change what it lists by hand, and run it again until the list is empty. Asset names built at runtime, such as `image_tag "#{status}.png"`, can't be checked, so open those pages too.

The codemod makes these changes where it can, and lists the rest:

- Remove `sprockets-rails`, `sassc-rails` and any `require "sprockets/railtie"`, then run `bundle install`. If another gem still brings Sprockets in, look in `Gemfile.lock` for the gem that depends on it.
- Delete `app/assets/config/manifest.js`. Propshaft publishes every file in the asset paths.
- Replace Sprockets directives: `*= require reset` in a `.css` file becomes `@import url("/reset.css")`. `//= require` in JavaScript needs an import or an importmap pin.
- Remove `config.assets.css_compressor`, `config.assets.js_compressor`, `config.assets.compile` and `config.assets.precompile`. They have no effect.
- Replace hardcoded paths such as `/assets/logo.png` with `image_tag "logo.png"` or `asset_path("logo.png")`. Propshaft only serves URLs that include the digest.
- Replace `"/assets/logo.png"` in JavaScript with `RAILS_ASSET_URL("/logo.png")`. Propshaft replaces it with the digested URL.
- Move images used by `config/` or static pages such as `public/404.html` to `public/`, and use their path there (`"/logo.png"`).
- Fix helpers that name a missing file, as Propshaft raises an error for them.
- Convert `.css.erb`, `.js.erb` and CoffeeScript assets to plain CSS and JavaScript. Propshaft has no preprocessors.
- Replace `asset-url("logo.png")` and `image-url("logo.png")` in stylesheets with `url("/logo.png")`. Propshaft adds the digest.
- Sass files are only compiled if they are imported by `application.scss` or listed in [`layout_css_files`](#custom-layout-css-files).
- Run `bin/rails assets:clobber` once to delete the files Sprockets compiled.

### 3. Create the builds directory and ignore its output

```bash
touch app/assets/builds/.keep
```

```gitignore title=".gitignore"
/app/assets/builds/*
!/app/assets/builds/.keep
```

## Custom layout CSS files

To compile extra host-app stylesheets alongside the Catalyst stylesheets (e.g. for a public-facing layout), register them with `layout_css_files`. Each entry is a path relative to `app/assets/stylesheets/` and compiles to `app/assets/builds/<basename>.css` with the same Sass flags and load paths as the core stylesheets.

```ruby
# config/initializers/catalyst.rb
Catalyst.configure do |config|
  config.layout_css_files = ['public.scss', 'layouts/embedded.scss']
end
```

| Source                                         | Output                           |
| ---------------------------------------------- | -------------------------------- |
| `app/assets/stylesheets/public.scss`           | `app/assets/builds/public.css`   |
| `app/assets/stylesheets/layouts/embedded.scss` | `app/assets/builds/embedded.css` |

The output name comes from the basename only, regardless of subdirectory depth.

## Stylesheet import paths

To `@import`/`@use` stylesheets shipped inside Ruby gems (e.g. `bootstrap`), register their stylesheet directories. Each entry is passed to the Sass compiler as a `--load-path`.

```ruby
# config/initializers/catalyst.rb
Catalyst.configure do |config|
  config.stylesheet_import_paths = [
    "#{Gem.loaded_specs['bootstrap'].full_gem_path}/assets/stylesheets"
  ]
end
```

Entries are plain paths — `assets/stylesheets`, not `--load-path=assets/stylesheets`.

## Rake commands

| Command               | What it does                                                                                          |
| --------------------- | ----------------------------------------------------------------------------------------------------- |
| `catalyst:scss:build` | Compiles `catalyst/application.css.scss`, `ct_session.css.scss` and `application.scss` into `app/assets/builds/`. |
| `catalyst:scss:watch` | Recompiles automatically when source files change — use during development.                           |
| `assets:precompile`   | Runs the CSS build automatically, so production deploys always have fresh CSS.                        |
| `test:prepare`        | Runs the CSS build before tests; `bin/rails spec` and `bin/rails test` run it for you.                |

## File structure

```
your-app/
├── app/assets/
│   ├── builds/           # Compiled CSS output (generated)
│   │   ├── catalyst/
│   │   │   ├── application.css
│   │   │   └── ct_session.css
│   │   └── application.css
```

## Troubleshooting

### Common Issues

**"npm install failed"**

- Ensure Node.js and npm are installed
- Check that the Catalyst engine directory exists and is accessible

**Compiled CSS not updating**

- Run `rake catalyst:scss:build` manually to force rebuild
- Check file permissions in `app/assets/builds/`

## Related

- [Configuration](./configuration.md)
- [UI](./ui/index.md)

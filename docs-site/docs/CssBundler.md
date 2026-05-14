# CSS Bundler

## Overview

CM Admin includes a CSS bundling system that compiles Sass/SCSS stylesheets. The bundler handles both the core CM Admin stylesheets and your application's custom styles

The system is built around a shared helper module `CmAdminCssBundler` that provides common functionality for running yarn-based CSS build processes.

## How It Works

The CSS bundler follows these steps:

1. **Install dependencies** — Runs `yarn install` in the CM Admin engine directory
2. **Execute build script** — Runs the specified yarn script (e.g., `build:css`, `watch:css`)
3. **Compile stylesheets** — Uses Sass to compile SCSS files to CSS with optimized flags

## Application Setup

### Step 1 — Ensure application stylesheet exists

Create or update your main application stylesheet:

```scss
// app/assets/stylesheets/application.scss
```

**NOTES**:

1. File should be scss
2. No File on application should have, remove from `app/assets/stylesheets/application.scss` and `cm_admin/app/assets/stylesheets/cm_admin/custom.css`

```css
*= require_tree .
*= require_self
```

3. you can include any other stylesheets using `@import` directive in application.scss, it is the entry point for all your stylesheets.

### Step 2 — Remove stylesheet inclusion from manifest.js

```javascript
// app/assets/config/manifest.js

//= link_directory ../stylesheets .css
```

### Step 3 — Add CSS build to manifest.js

```javascript
// app/assets/config/manifest.js

//= link_tree ../builds
```

### Step 4 - Add .keep file to builds directory

```bash
# Create .keep file to ensure directory is tracked by git
touch app/assets/builds/.keep
```

### Step 5 - Update gitignore

```bash
/app/assets/builds/*
!/app/assets/builds/.keep
```

## Rake Commands

### Build Commands

```bash
# Build all CSS files for production (already enhanced in assets:precompile rake task)
rake cm_admin:scss:build
```

These commands:

- Compile `cm_admin.css.scss` → `cm_admin.css`
- Compile `cm_session.css.scss` → `cm_session.css`
- Compile `application.scss` → `application.css`
- Place outputs in `app/assets/builds/`

### Watch Commands

```bash
# Watch for changes and auto-recompile during development
rake cm_admin:scss:watch
```

These commands start the Sass compiler in watch mode, automatically recompiling when source files change.

### Integration with Assets Precompile

The CSS build automatically runs during `assets:precompile`:

```bash
rake assets:precompile
```

This ensures your CSS is always up-to-date when deploying to production.

## File Structure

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

**"yarn install failed"**

- Ensure Node.js and Yarn are installed
- Check that the CM Admin engine directory exists and is accessible

**Compiled CSS not updating**

- Run `rake cm_admin:scss:build` manually to force rebuild
- Check file permissions in `app/assets/builds/`

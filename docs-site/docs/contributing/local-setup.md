---
title: "Local Setup"
sidebar_label: 💻 Local Setup
description: "Set up the Catalyst gem locally and connect it to another Rails app for development."
sidebar_position: 1
---

# Local Setup

This guide covers how to set up the `Catalyst` gem (internally referred to as Catalyst) locally and connect it to another Rails application for development and testing.

## Overview

`Catalyst` is a Ruby on Rails admin panel gem. This repository contains both the gem source and a `feature-app/` Rails application that can be used to test changes.

When developing new features or fixing bugs, you typically want to point a host Rails app at your local copy of `Catalyst` instead of the published gem.

## Prerequisites

- Ruby 3.3.0 or higher
- Bundler
- A supported Rails application (the `feature-app/` in this repo or another project)
- PostgreSQL (if running the `feature-app/`)
- Node.js (if building the documentation site)

## Local Setup

### 1. Clone the repository

```bash
git clone git@github.com:commutatus/catalyst.git
cd Catalyst
```

### 2. Install gem dependencies

```bash
bundle install
```

This installs the dependencies declared in the root `Gemfile`.

### 3. Run the feature app

The `feature-app/` directory is a Rails application configured to load `Catalyst` from the local path.

```bash
cd feature-app
bundle install
bin/rails db:prepare
bin/rails server
```

Visit `http://localhost:3000` to see the admin panel in action.

## Connect to Another Local App

To test `Catalyst` changes in a different Rails project, point that project's Gemfile to your local checkout.

### 1. Update the host app's Gemfile

Open the host app's `Gemfile` and change the `Catalyst` line to use a local path:

```ruby
gem "better-platforms-catalyst", path: '../catalyst'
```

Make sure the relative path matches your directory layout. For example, if `Catalyst` and the host app are siblings:

```
workspace/
├── Catalyst/
└── my-rails-app/
```

Then the path from `my-rails-app` is `../catalyst`.

### 2. Install dependencies

```bash
cd my-rails-app
bundle install
```

Bundler will now resolve `Catalyst` from the local directory instead of RubyGems or GitHub.

### 3. Restart the server

```bash
bin/rails server
```

Any code changes you make in `Catalyst/` are reflected in the host app after a server restart.

## Verify Changes

When making changes to the gem:

1. Edit the source files in the root `Catalyst` directory.
2. Restart the host app or `feature-app` server.
3. Reload the page in your browser.

If the change affects assets, styles, or JavaScript, you may also need to clear the host app's tmp cache:

```bash
bin/rails tmp:clear
```

## Troubleshooting

- **Bundle cannot find the local gem**: Double-check the relative `path:` in the host app's Gemfile.
- **Changes not appearing**: Restart the Rails server. The gem is loaded at boot time, not on every request.
- **Database errors in `feature-app`**: Run `bin/rails db:prepare` or `bin/rails db:create db:migrate` before starting the server.
- **Sprockets or asset errors**: Make sure the host app includes the required `Catalyst` assets in its manifests.

## Related

- [Catalyst Introduction](../getting-started/introduction.md)
- [Catalyst Starter Pack](https://github.com/commutatus/cm-admin-panel-demo) — example Rails app using `Catalyst`

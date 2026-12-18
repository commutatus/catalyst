---
slug: /
title: Introduction
sidebar_label: 👋 Introduction
description: Catalyst (formerly CM Admin) is a Rails engine that builds a full admin panel from a Ruby DSL in your models.
sidebar_position: 1
---

# Introduction

Catalyst (formerly **CM Admin**) is a Ruby on Rails engine that turns a DSL declared in your models into a complete admin panel: listings, detail pages, forms, filters, actions, roles and more.

```ruby title="app/models/concerns/catalyst/admin/blog_post.rb"
catalyst do
  actions only: %i[index show new create edit update destroy]

  index do
    filter %i[title], :search, placeholder: "Search"
    column :title
    column :status, field_type: :badge, badge_class: { draft: "ct-badge-yellow", published: "ct-badge-green" }
  end
end
```

## What you get

- **[Views](../views/index.md)**: index (table, card or kanban), show, new, edit and destroy pages.
- **[Fields](/docs/fields)** and **[Filters & Search](/docs/filters-search)**: field types, selects, badges, advanced filters, global search and saved views.
- **[Actions](/docs/actions)**: custom, bulk and grouped actions, CSV imports and multi-step forms.
- **[Access Control](/docs/access-control)**: authentication, OTP login and role-based permissions.
- **[Features](../features/index.md)**: auditing, comments, emails, webhooks, cron jobs, dashboards, Catalyst AI and an MCP server.

## How these docs are organised

| Section                                      | Use it to                                        |
| -------------------------------------------- | ------------------------------------------------ |
| [Getting Started](./installation.md)         | Install the gem and build your first admin page. |
| Views → Customization                        | Learn and configure one product area at a time.  |
| [Reference](/docs/reference)           | Look up every DSL method, option and generator.  |
| [Upgrading](../upgrading/index.md)           | Apply the steps each release needs.              |
| [Release Notes](../release-notes/index.md)   | See what changed in every release.               |

Working on the gem itself? See [Contributing](../contributing/local-setup.md).

## Demo

- Live demo: [demo.betterplatforms.net](https://demo.betterplatforms.net/users/sign_in)
- Demo app source: [commutatus/cm-admin-panel-demo](https://github.com/commutatus/cm-admin-panel-demo)

## Next steps

1. [Install Catalyst](./installation.md)
2. [Build your first admin page](./quickstart.md)

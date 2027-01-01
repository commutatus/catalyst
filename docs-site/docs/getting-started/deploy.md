---
title: Deploy
sidebar_label: 🚢 Deploy
description: Deploy a new Catalyst app to Render with the button in its README.
sidebar_position: 5
---

# Deploy

The [app template](./quickstart.md) adds a **Deploy to Render** button to your app's README.

The button needs your repository's address, so run this once after your first push:

```bash
bin/rails generate catalyst:deploy_buttons
git commit -am "Point the deploy button at this repository"
git push
```

An app set up before the button existed gets it, and the files below, from the same command. It doesn't change files you already have.

| File                  | What it does                                                        |
| --------------------- | ------------------------------------------------------------------- |
| `render.yaml`         | Creates a free web service and a free Postgres database on Render   |
| `bin/deploy-database` | Creates or migrates the database, then runs your seeds              |
| `config/puma.rb`      | Gets a setting that lets background jobs run inside the web process |

## Deploy to Render

1. For a private repository, install [Render's GitHub App](https://render.com/docs/github).
2. Click the button and enter your email as `FIRST_USER_EMAIL`.
3. When the deploy finishes, sign in with that email. The password is `FIRST_USER_PASSWORD`, under Environment in the Render dashboard.

Render deploys again on every push to your default branch.

## The first user

`db/seeds.rb` creates a user with the default role when both `FIRST_USER_` variables are set and there are no users yet. There is no default password in production.

An app set up before the button existed doesn't have this code. Add it to the end of `db/seeds.rb` and run the generator before you deploy:

```ruby title="db/seeds.rb"
if ENV["FIRST_USER_EMAIL"].present? && ENV["FIRST_USER_PASSWORD"].present? && User.none?
  User.create!(email: ENV["FIRST_USER_EMAIL"], password: ENV["FIRST_USER_PASSWORD"], ct_role: role)
end
```

Seeds run on every deploy, so write your own so that they can run again safely.

## Permissions after a deploy

The first deploy creates the default role with every permission. Later deploys never change its permissions, so what you set on the Roles page stays.

A model or action you add later is closed to every role until you turn on its permissions under **Roles** in the admin.

## Before real use

- **Free plans**: a free database expires after 30 days, and a free service sleeps when idle. Background jobs only run while it is awake.
- **Files**: uploads are lost on every deploy, and exports fail, until you set up [cloud storage](https://guides.rubyonrails.org/active_storage_overview.html).
- **Emails**: password resets and other emails need an SMTP server and your domain in `config/environments/production.rb`.
- **Cron jobs**: [Catalyst's cron jobs](../features/cron-jobs.md) and its Sidekiq dashboard need Redis and a Sidekiq process, which the button doesn't create. The rest of the admin doesn't use Redis.

## One database for everything

Rails keeps its cache, job queue and Action Cable messages in separate databases in production. Render's free plan has one, so `render.yaml` points `CACHE_DATABASE_URL`, `QUEUE_DATABASE_URL` and `CABLE_DATABASE_URL` at it too.

`db:prepare` skips the tables of a database that isn't empty. `bin/deploy-database` therefore runs `bin/rails catalyst:load_missing_schemas`, which loads each schema that has none of its tables yet.

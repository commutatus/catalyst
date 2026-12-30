---
title: Deploy
sidebar_label: 🚢 Deploy
description: Deploy a new Catalyst app to Render or Replit with the buttons in its README.
sidebar_position: 5
---

# Deploy

The [app template](./quickstart.md) adds two buttons to your app's README: **Deploy to Render** and **Run on Replit**.

The buttons need your repository's address, so run this once after your first push to GitHub:

```bash
bin/rails generate catalyst:deploy_buttons
git commit -am "Point the deploy buttons at this repository"
git push
```

An app set up before the buttons existed gets them, and the files below, from the same command. It doesn't change files you already have.

| File                  | What it does                                                        |
| --------------------- | ------------------------------------------------------------------- |
| `render.yaml`         | Creates a free web service and a free Postgres database on Render   |
| `.replit`             | Runs and publishes the app on Replit                                |
| `bin/deploy-database` | Creates or migrates the database, then runs your seeds              |
| `config/puma.rb`      | Gets a setting that lets background jobs run inside the web process |

## Render

1. For a private repository, install [Render's GitHub App](https://render.com/docs/github).
2. Click the button and enter your email as `FIRST_USER_EMAIL`.
3. When the deploy finishes, sign in with that email. The password is `FIRST_USER_PASSWORD`, under Environment in the Render dashboard.

Render deploys again on every push to your default branch.

## Replit

1. Click the button. It only works for public GitHub repositories; import a private one at [replit.com/import](https://replit.com/import).
2. Run the app and open the preview in a new tab. The app doesn't allow other sites, such as Replit's editor, to embed it.
3. To publish, add `SECRET_KEY_BASE` (from `bin/rails secret`), `FIRST_USER_EMAIL` and `FIRST_USER_PASSWORD` to the production app secrets first.

## The first user

`db/seeds.rb` creates a user with the default role when both `FIRST_USER_` variables are set and there are no users yet. There is no default password in production.

An app set up before the buttons existed doesn't have this code. Add it to the end of `db/seeds.rb` and run the generator before you deploy:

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

- **Free plans**: on Render, a free database expires after 30 days, and a free service sleeps when idle. Background jobs only run while it is awake.
- **Files**: uploads are lost on every deploy, and exports fail, until you set up [cloud storage](https://guides.rubyonrails.org/active_storage_overview.html).
- **Emails**: password resets and other emails need an SMTP server and your domain in `config/environments/production.rb`.
- **Cron jobs**: [Catalyst's cron jobs](../features/cron-jobs.md) and its Sidekiq dashboard need Redis and a Sidekiq process, which the buttons don't create. The rest of the admin doesn't use Redis.

## One database for everything

Rails keeps its cache, job queue and Action Cable messages in separate databases in production. Free plans have one, so the config points `CACHE_DATABASE_URL`, `QUEUE_DATABASE_URL` and `CABLE_DATABASE_URL` at it too.

`db:prepare` skips the tables of a database that isn't empty. `bin/deploy-database` therefore runs `bin/rails catalyst:load_missing_schemas`, which loads each schema that has none of its tables yet.

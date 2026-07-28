# CM Admin Lookbook App

This is a standalone Rails application whose only purpose is to host the [Lookbook](https://lookbook.build/) previews for CM Admin components.

It sits next to `feature-app` inside the `cm-admin` repository and consumes the local `cm-admin` gem via the same path reference (`../`).

---

**Tech Stack**

- Ruby on Rails
- CM Admin (local path gem)
- Lookbook / ViewComponent

---

**System Requirements**

- Ruby **3.4.2**
- PostgreSQL
- Node.js (for Tailwind CSS build tooling used by `cm-admin`)

---

**Running locally**

```bash
bundle install
rails db:setup
rails s
```

The Lookbook interface is mounted at `/`.

---

**Deployment**

This app is intended to be deployed to Hatchbox in the same way as the `bridge` project.

- Set up a new Hatchbox app pointed at the `cm-admin` repository and configure the **app directory** to `lookbook-app`.
- Use the same Hatchbox environment-variable conventions as `bridge`:
  - `DATABASE_URL` / `DATABASE_USERNAME`, `DATABASE_PASSWORD`, `DATABASE_HOST`
  - `RAILS_MASTER_KEY` for encrypted credentials
- `bridge` already uses Hatchbox automated deployment; follow the same pattern for this app.
- Because `cm-admin` is referenced via `path: '../'`, Hatchbox will check out the whole `cm-admin` repo and bundle the gem from the parent directory, just like `bridge` does with `../cm-admin`.

---

**Notes**

- Authentication, admin routes, Sidekiq, and mailer-related gems from `feature-app` have been stripped; only the Lookbook engine and a health-check endpoint remain.
- Components required by `cm-admin` itself (for example `ApplicationRecord`, `ApplicationPolicy`) are kept in a minimal form so the gem can boot.
- Component previews live in `app/previews/` and use the `lookbook` layout in `app/views/layouts/lookbook.html.erb`.
- Tailwind CSS for previews is built by the `lookbook:build` rake task, which is hooked into `assets:precompile`.

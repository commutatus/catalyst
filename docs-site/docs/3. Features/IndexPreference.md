# 🕒 **Index Preference Documentation**
## 📌 Overview

The **Index Preference or Manage Column**  feature allows you to manage the columns on the list page of any model within the `cm-admin` interface.
Similar to the pagination, the Index Preference is available without any DSL code.

---

## ✨ Features

* User can hide certain columns which they do not want to see.
* Columns can be configured as hidden by default while remaining available in Manage Columns.

---

## 🙈 Hidden by Default Columns

Use `hidden_by_default: true` on a `column` to exclude it from the initial table view.
The column still appears under the "Hidden" section of the Manage Columns panel, and users can enable it like any other column.

```ruby
cm_index do
  column :name
  column :email
  column :created_at, field_type: :date, hidden_by_default: true
end
```

**Notes:**

* `hidden_by_default` only defines the initial state — once a user saves a column preference, their selection takes precedence.
* "Reset to Default" restores the configured default, i.e. the column becomes hidden again.
* `hidden_by_default` cannot be combined with `lockable`, and at least one column in `cm_index` must be visible by default.

---

## 🛠️ Setup Instructions

### 1. 📦 Run the CmIndexPreference Generator

Generate the migration files:

```bash
rails g cm_admin:add_cm_index_preference
```

---
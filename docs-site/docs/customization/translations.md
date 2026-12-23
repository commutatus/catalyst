---
title: Translations
sidebar_label: 🌐 Translations
description: Translate Catalyst labels at runtime with the i18n-active_record backend and the Translations page.
sidebar_position: 4
---

# Translations

Catalyst uses `i18n-active_record` so admins can override labels in any language at runtime, without editing locale files.

## Setup

### 1. Install the i18n-active_record backend

```bash
rails generate i18n:active_record:install
```

### 2. Add a `locale` column to your users table

```ruby
class AddLocaleToUser < ActiveRecord::Migration[7.2]
  def change
    add_column :users, :locale, :string, default: "en"
  end
end
```

### 3. Chain the database backend in front of the default one

```ruby title="config/initializers/i18n_active_record.rb"
require "i18n/backend/active_record"

I18n.backend = I18n::Backend::Chain.new(
  I18n::Backend::ActiveRecord.new, # DB-backed translations (editable at runtime)
  I18n.backend                     # fallback to the default Simple backend
)

I18n::Backend::ActiveRecord.configure do |config|
  config.cache_translations = true # defaults to false
  config.scope = "catalyst"        # defaults to nil
end
```

### 4. Switch the locale per request

In your Catalyst application controller:

```ruby
around_action :switch_locale

def switch_locale(&action)
  locale = params[:locale] || Current.user.locale || I18n.default_locale
  I18n.with_locale(locale, &action)
end
```

## How it works

The `I18n::Backend::Chain` checks the database first — anything an admin saved on the Translations page wins — then falls back to the bundled locale files. `config.scope = "catalyst"` keeps these keys separate from your app's own translations.

:::note
Apps upgrading from CM Admin that used `config.scope = "cm_admin"` must change the initializer and migrate the existing rows to the `catalyst` scope. See [the v10.0.0 upgrade guide](../upgrading/v10.0.0.md#translation-storage-scope-moves-to-catalyst).
:::

## Recipes

### Add a translation

Open `/cm_admin/translations` and create a translation with:

- **key** — the source text, e.g. `Edit`
- **value** — the translated text, e.g. `يحرر`
- **locale** — the language code, e.g. `ar`

:::note
Success messages are not translated yet.
:::

## Troubleshooting

### `db:create`, `db:prepare` or `db:setup` fails with `ActiveRecord::NoDatabaseError`

Apps installed with Catalyst 11.0.3 or older have an initializer that queries the database while the app boots, so these commands fail when the database doesn't exist yet. Upgrading the gem doesn't change the file. Edit it by hand:

```ruby title="config/initializers/i18n_active_record.rb"
# Before
if Translation.table_exists?

# After
translations_table_exists = begin
  Translation.table_exists?
rescue ActiveRecord::NoDatabaseError
  false
end

if translations_table_exists
```

Keep the rest of the file as it is. An initializer without `Translation.table_exists?`, such as the one in [step 3](#3-chain-the-database-backend-in-front-of-the-default-one), doesn't need this change.

## Related

- [Configuration](./configuration.md)

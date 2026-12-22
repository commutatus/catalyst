---
title: Global Search
sidebar_label: 🔍 Global Search
description: Search records across models from anywhere with Cmd/Ctrl + K.
sidebar_position: 5
doc_type: feature
---

# Global Search

Users press **⌘ + K** / **Ctrl + K** anywhere to search records across models. Results use each model's `:search` filter, respect role permissions and return up to 5 records per model. Models are searched in parallel; the modal also suggests matching model pages (typing "user" suggests the Users index page) and supports keyboard navigation.

## Quick example

```ruby title="config/initializers/catalyst.rb"
Catalyst.configure do |config|
  config.global_search_models = [User, Post, Order]
end
```

```ruby
index do
  filter %i[email first_name last_name], :search
end
```

## Setup

### Step 1 — Register models for global search

In your Catalyst initializer (e.g., `config/initializers/catalyst.rb`), add the models you want to be searchable:

```ruby
Catalyst.configure do |config|
  config.global_search_models = [User, Post, Order]
end
```

> **Note:** The order of models in this array determines the display order of results.

### Step 2 — Ensure a search filter exists

Each model must have a `:search` filter defined in its `index` block. Global search uses this filter to query records.

```ruby
catalyst do
  index do
    filter %i[email first_name last_name], :search, placeholder: 'Search by name or email'
    column :first_name
    column :last_name
    column :email
  end
end
```

> **Important:** If a model does not have a `:search` filter on its index action, it will be silently skipped during global search.

### Step 3 — Define `ct_display_name`

By default, search results display as `"ModelName #id"` (e.g., "User #42"). To show a more meaningful title, define `ct_display_name` on your model:

```ruby
class User < ApplicationRecord
  def ct_display_name
    "#{first_name} #{last_name}"
  end
end
```

```ruby
class Post < ApplicationRecord
  def ct_display_name
    title
  end
end
```

### Step 4 — Customize subtitle fields

Each search result can display additional metadata below the title. By default, `global_search_fields` is set to `[:id, :created_at, :updated_at]`. You can override this per model by setting the `global_search_fields` attribute:

```ruby
catalyst do
  global_search_fields %i[email status created_at]

  index do
    filter %i[email first_name], :search
    column :email
    column :status, field_type: :badge
    column :created_at, field_type: :date
  end
end
```

> **Note:** The fields listed in `global_search_fields` must also be defined as columns in `index`. Only columns that exist in the index view and pass their `display_if` condition will be shown.

## How It Works

1. User opens the search modal via **⌘ + K** / **Ctrl + K** or by clicking the search icon.
2. After typing at least 2 characters, a debounced request (300ms) is sent to the server.
3. The server iterates over `global_search_models` in parallel threads.
4. For each model:
   - Checks if the user's role has the `index` permission.
   - Checks if a `:search` filter is defined on the index action.
   - Applies the permission's scope and default scopes.
   - Runs the search filter and limits results to 5 records.
5. Results are sorted by the original model order and rendered via Turbo Stream.
6. Additionally, model pages matching the query string are suggested at the bottom.

## Options

### `Catalyst.config.global_search_models`

| Property               | Type    | Default | Description                                                              |
| ---------------------- | ------- | ------- | ------------------------------------------------------------------------ |
| `global_search_models` | `Array` | `[]`    | Array of ActiveRecord model classes to include in global search results. |

### `global_search_fields` (per model)

| Property               | Type    | Default                           | Description                                                          |
| ---------------------- | ------- | --------------------------------- | -------------------------------------------------------------------- |
| `global_search_fields` | `Array` | `[:id, :created_at, :updated_at]` | Array of field identifiers to display as subtitle in search results. |

### Environment Variables

| Variable                         | Default | Description                                           |
| -------------------------------- | ------- | ----------------------------------------------------- |
| `GLOBAL_SEARCH_THREAD_POOL_SIZE` | `5`     | Number of threads used for concurrent model searches. |

## Recipes

```ruby
# config/initializers/catalyst.rb
Catalyst.configure do |config|
  config.global_search_models = [User, Post, Comment]
end
```

```ruby
# app/models/user.rb
class User < ApplicationRecord
  def ct_display_name
    "#{first_name} #{last_name}"
  end

  catalyst do
    icon_name 'fa fa-user'
    global_search_fields %i[email created_at]

    index do
      filter %i[email first_name last_name], :search, placeholder: 'Search users'
      column :first_name
      column :last_name
      column :email
      column :created_at, field_type: :date
    end
  end
end
```

```ruby
# app/models/post.rb
class Post < ApplicationRecord
  def ct_display_name
    title
  end

  catalyst do
    icon_name 'fa fa-file-text'
    global_search_fields %i[status created_at]

    index do
      filter %i[title], :search, placeholder: 'Search posts'
      column :title
      column :status, field_type: :badge
      column :created_at, field_type: :date
    end
  end
end
```

## Notes

- Models without a `:search` filter or without the `index` permission are automatically excluded.
- The search respects all default scopes and action-level scopes configured on the model.
- The search modal will not open if another modal is already visible on the page.
- The placeholder in the search input automatically shows the first 3 configured model names.

## Related

- [Filters](./filters.md)
- [Configuration](../customization/configuration.md)

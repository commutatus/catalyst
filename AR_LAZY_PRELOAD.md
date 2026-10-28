# ArLazyPreload Integration Guide

## Overview

**ArLazyPreload** is a Ruby gem that brings lazy loading associations for Active Record models. It's particularly useful for your Rails engine gem (`cm-admin`) where association lists are often determined dynamically.

## Why This Gem Helps Your Codebase

Your project uses `includes`/`eager_load` extensively across:

- **Service objects** (`app/services/cm_admin/actions/`)
- **Filtering logic** (`app/services/cm_admin/actions/filtering.rb`)
- **Model associations** throughout the codebase
- **GraphQL integration** (generators exist but not fully implemented)

The gem is ideal because:

1. **Dynamic association loading** - When the exact associations needed aren't known upfront (e.g., GraphQL selection sets, filter-dependent associations)
2. **Performance** - Loads all associated records for all records from the initial relation in a single query
3. **GraphQL perfect fit** - The gem's author specifically recommends it for GraphQL use cases
4. **Drop-in replacement** - Can be used as a direct replacement for `includes`/`preload`

## Installation

Add to your `Gemfile`:

```ruby
gem 'ar_lazy_preload'
```

Then run:

```bash
bundle install
```

### Optional Configuration

Create `config/initializers/ar_lazy_preload.rb`:

```ruby
# Enable auto-preload mode - uses lazy_preload instead of includes/preload everywhere
ArLazyPreload.config.auto_preload = true
```

Or configure selectively:

```ruby
ArLazyPreload.config do |config|
  # Only auto-preload these associations
  config.only = [:assignees, :comments]
  # Exclude these
  config.except = [:tmp_tables, :complex_joins]
end
```

## Usage Patterns

### 1. Basic Lazy Preload

Replace `includes` with `lazy_preload`:

```ruby
# Before
records = CmSupportTicket.includes(:assignees, :comments).all

# After
records = CmSupportTicket.lazy_preload(:assignees, :comments).all
```

### 2. With Scopes/Relations

```ruby
# Lazy preload works with scopes
tickets = CmSupportTicket.where(name: "urgent")
tickets = tickets.lazy_preload(:assignees)
# Associations loaded on first access
assignee_names = tickets.first.assignee_names
```

### 3. Multiple Associations

```ruby
# Load multiple associations at once
records = Model.lazy_preload(:association1, :association2, :association3)
```

### 4. Auto-Preload Mode (Recommended for cm-admin)

With `ArLazyPreload.config.auto_preload = true`, you can continue using `includes` and it will automatically behave as lazy preload. This is ideal for your codebase since you have many `includes` calls across services.

**Enabled in `feature-app`** via `config/initializers/ar_lazy_preload.rb`:

```ruby
ArLazyPreload.config.auto_preload = true
```

With `auto_preload`, every accessed association is preloaded for the whole relation on first access — `eager_load_associations` declarations become optional. Tradeoff: it occasionally preloads an association only a single record needed. Note this stays a host-app choice — the engine intentionally does not enable it itself, since a gem shouldn't silently change ActiveRecord behavior for every consuming app.

## Integration with Your Codebase

### Current Patterns That Benefit

Based on your code, here are the best places to start:

#### A. Service Objects (`app/services/cm_admin/actions/`)

Your service objects use dynamic `includes` based on action configurations:

```ruby
# app/services/cm_admin/actions/index.rb
records = records.includes(action.eager_load_associations) if action.eager_load_associations.present?
```

**Replace with:**
```ruby
records = records.lazy_preload(*action.eager_load_associations) if action.eager_load_associations.present?
```

#### B. Filtering Logic (`app/services/cm_admin/actions/filtering.rb`)

```ruby
# Line 113
records = records.includes(model.eager_load_associations) if model.eager_load_associations.present?

# Line 195-197
eager_load_associations = current_action.eager_load_associations.presence ||
  CmAdmin::Models::Action.find_by(associated_model, name: "index")&.eager_load_associations.presence
child_records = child_records.includes(eager_load_associations) if eager_load_associations.present?
```

**Replace with lazy_preload** in these sections.

#### C. Model Associations

Your models have various associations (`has_many`, `belongs_to`, `through` relationships). Any place where association lists are dynamic or uncertain should use `lazy_preload`.

### GraphQL Integration

When you implement GraphQL resolvers, `ar_lazy_preload` is especially valuable:

```ruby
# Example GraphQL resolver
class CmSupportTicketType < GraphQL::Schema::Type
  field :assignees, [CmAdmin::EmployeeType], null: true
  
  def assignees
    # Lazy preload - only loads when actually accessed by client
    object.lazy_preload(:assignees) if object.respond_to?(:lazy_preload)
    object.assignees
  end
end
```

## Performance Benefits

Based on the gem's benchmarks:

- **Query reduction**: Multiple `N+1` queries collapse into single queries
- **Memory efficiency**: Loads only what's needed, when needed
- **No upfront cost**: Associations aren't loaded until first access

## Migration Checklist

1. ✅ Add gem to Gemfile
2. ✅ Run `bundle install`
3. ✅ If using auto-preload mode, create initializer
4. 🔄 Replace `includes` with `lazy_preload` in new code
5. 🔄 Consider auto-preload mode for existing `includes` calls
6. ✅ Test that associations still load correctly
7. ✅ Monitor query performance (look for reduced query count)

## Troubleshooting

### Association Not Found

If you get `ActiveRecord::AssociationNotFoundError`, ensure the association name is correct and the model has that reflection.

### Mixed Usage

You can mix `includes` and `lazy_preload` in the same application. The gem only intercepts `lazy_preload` calls by default.

### Auto-Preload Conflicts

If using `auto_preload = true` and experiencing issues, you can opt-out by using `includes` explicitly in specific cases, or configure `config.only`/`config.except`.

## Related Gems in Your Project

Consider these complementary optimizations:

- **`bullet` gem**: Detects N+1 queries during development
- **`rack-mini-profiler`**: Profile query performance
- **GraphQL query batching**: Combine with lazy_preload for GraphQL APIs

---

**Last Updated**: October 2026  
**Gem**: `ar_lazy_preload` by Dmitry Tsepelev  
**Project**: cm-admin (Rails admin engine gem)
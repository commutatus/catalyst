---
description: Generate comprehensive RSpec system tests for a cm-admin feature
---

# Generate cm-admin Feature Specs

Your task is to generate comprehensive RSpec system tests for [FEATURE_NAME] based on the provided concern file and its implementation.

## Step 0 — Understand the Request

The user will specify:
- **Feature name** (e.g., filters, sorting, pagination, export, columns, comments)
- **Primary concern file** (e.g., `app/models/concerns/cm_admin/demo_form.rb`)
- **Which behaviors to test** — the feature may have variants like `filter_with`, `active_by_default`, custom scopes, etc.

## Step 1 — Read the Implementation

Before writing any test, study these files:
1. **Concern file** — the cm_admin DSL block (filters, columns, actions, etc.)
2. **Model file** — scopes, enums, associations, validations
3. **Helper methods** — `app/helpers/cm_admin/custom_helper.rb` for select options, etc.
4. **Library source** — `lib/cm_admin/models/` for internal behavior (e.g., `filter.rb`, `action.rb`, `column.rb`)
5. **Controller** — `app/controllers/cm_admin/resource_controller.rb` for how features are applied
6. **View helpers** — `lib/cm_admin/view_helpers/` for rendering logic

Only test behavior that is clearly defined in the implementation. Do not guess or hallucinate features.

## Step 2 — Read Existing Specs for Style

Check `feature-app/spec/cm_admin/` for conventions. Follow the same patterns:

```ruby
# Auth & setup
include Warden::Test::Helpers
let(:user) { FactoryBot.create(:admin_user) }
before { login_as(user) }

# Data — use let!/let, never create inside `it` blocks
let!(:record) { FactoryBot.create(:demo_form, name: 'Alpha', ...) }

# Helpers available
fill_in_search_field('text')       # search input + enter
set_flatpickr_date('field_id', 'YYYY-MM-DD')  # date picker
```

## Step 3 — Determine Model & File Structure

### Use existing models

**Always use existing models** (e.g., `User`, `Constant`, `DemoForm`). Update the existing concern file in `app/models/concerns/cm_admin/[model_name].rb` to add the feature.

**Only create new models if absolutely required** — e.g., when testing conflicting variants of the same feature (like `filter_with` vs normal filters) that cannot coexist on the same model.

### If you create new models:
1. **Model file** — `feature-app/app/models/[model_name].rb`
   - `self.table_name = '[base_table_name]'` (reuse existing table)
   - Include shared scope concerns if needed
   - Include the cm_admin concern
2. **Concern file** — `feature-app/app/models/concerns/cm_admin/[model_name].rb`
   - Define the cm_admin DSL block with the feature configuration
   - Use `actions only: []` + only `cm_index` if only index page is needed
3. **Factory** — Add to `feature-app/spec/factories/[base_table_name].rb` as:
   ```ruby
   factory :model_name, parent: :[base_factory_name], class: 'ModelName' do
   end
   ```
4. **Permissions** — Add model name to the `models` array in `spec/factories/cm_roles.rb`
5. **Helper methods** — Add to `app/helpers/cm_admin/custom_helper.rb` if filters use `helper_method:`

**Example using existing `User` model:**
- No new model needed — just add the feature to `app/models/concerns/cm_admin/user.rb`
- No new factory — use existing `:admin_user` factory
- No new permissions — `User` is already in `cm_roles.rb`

### Shared scopes
If multiple models need identical scopes (e.g., custom filter scopes), extract them into a shared concern:
```ruby
# app/models/concerns/custom_[feature]_scopes.rb
module Custom[Feature]Scopes
  extend ActiveSupport::Concern
  included do
    scope :custom_search, lambda { |query| ... }
  end
end
```

## Step 4 — Design Test Data

Create a **minimal set of shared records** at the context level using `let!`. Each record should have distinct attribute combinations so it can be reused across multiple test groups.

### Rules:
- **Never depend on seed data** — don't use `User.first`, `Constant.first`, etc. in `default_value` lambdas. Use static values or boolean columns instead.
- **Design records to be distinguishable** — each record should match different filter/sort criteria
- **Extract repeated computed values** into top-level `let` blocks (e.g., formatted dates, URLs)

Example pattern:
```ruby
let!(:alpha) { create(:factory, name: 'Alpha Record', status: :published, age: 25, is_active: true, created_at: 1.day.ago) }
let!(:beta)  { create(:factory, name: 'Beta Record',  status: :draft,     age: 70, is_active: false, created_at: 1.year.ago) }
let!(:gamma) { create(:factory, name: 'Gamma Record', status: :rejected,  age: 40, is_active: true, created_at: 1.day.ago) }
```

## Step 5 — Organize Spec Files

Place specs in `feature-app/spec/cm_admin/[feature_name]/`:

| File | What it tests |
|---|---|
| `[feature]_functionality_spec.rb` | Core behavior — does the feature work? URL params, data correctness, combined scenarios, edge cases |
| `[feature]_ui_spec.rb` | UI state — are elements rendered, pre-populated, visible/hidden on load? Chips, inputs, buttons |

### Spec file template:
```ruby
require 'rails_helper'

RSpec.describe '[Feature] - [Functionality/UI]', type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:other_user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  context '[ModelName]' do
    let!(:alpha) { FactoryBot.create(:model_name, name: 'Alpha Record', ...) }
    let!(:beta)  { FactoryBot.create(:model_name, name: 'Beta Record', ...) }

    context '[sub-feature type]' do
      it 'does X via URL' do
        visit '/cm_admin/[model_route_key]?params=value'
        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end
    end
  end

  # Only add variant contexts if you created separate models
  context '[ModelName][Variant]' do
    let!(:alpha) { FactoryBot.create(:model_name_variant, name: 'Alpha Record', ...) }
    let!(:beta)  { FactoryBot.create(:model_name_variant, name: 'Beta Record', ...) }

    context '[sub-feature type] (variant)' do
      it 'does X via custom scope' do
        visit '/cm_admin/[variant_model_route_key]?params=value'
        expect(page).to have_content('Alpha Record')
        expect(page).not_to have_content('Beta Record')
      end
    end
  end
end
```

## Step 6 — Test Categories to Cover

### Functionality spec:
1. **Each feature type/variant** — positive and negative assertions via URL params
2. **Combined features** — multiple features applied together
3. **Clear/reset** — clear button, `clear_filters=true` param
4. **Edge cases** — empty params, invalid params, boundary values
5. **JS interactions** — typing into search, clicking buttons (use existing helpers)

### UI spec (if feature has `active_by_default` or visual state):
1. **Pre-population** — inputs/dropdowns have correct default values on page load
2. **Element visibility** — chips, buttons, inputs rendered correctly
3. **Initial data** — correct records shown on first load with defaults applied

## Step 7 — Assertion Patterns

```ruby
# Content assertions
expect(page).to have_content('Alpha Record')
expect(page).not_to have_content('Beta Record')

# Count assertions
expect(page).to have_content('3 demo forms found')
expect(page).to have_content('0 demo forms found')

# CSS/element presence
expect(page).to have_css('.filter-chip')
expect(page).to have_css('.clear-btn.hidden', visible: :all)

# Input value checks
search_input = find('[data-behaviour="input-search"]')
expect(search_input.value).to eq('Alpha')

# JS interaction — assert positive first, then negative
fill_in_search_field('Alpha Record')
expect(page).to have_content('Alpha Record')     # passes immediately
expect(page).not_to have_content('Beta Record')   # waits for Turbo update

# URL param format reference
# search:        ?filters[search]=value
# multi_select:  ?filters[multi_select][column][]=value1&filters[multi_select][column][]=value2
# single_select: ?filters[single_select][column]=value
# range:         ?filters[range][column]=from+to+to
# date:          ?filters[date][column]=YYYY-MM-DD+to+YYYY-MM-DD
# clear:         ?clear_filters=true
```

## Step 8 — CI Safety Checklist

Before finalizing:
- [ ] No `User.first`, `Constant.first`, or any query in `default_value` that depends on seed data
- [ ] All models added to `cm_roles.rb` permissions array
- [ ] Factory uses `parent: :demo_form` with correct `class:` — no field duplication
- [ ] Helper methods added for any new `helper_method:` references in filters
- [ ] Shared scopes extracted if duplicated across models
- [ ] No `sleep` calls — use Capybara's built-in waiting (`have_content(..., wait: N)`)

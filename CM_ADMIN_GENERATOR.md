# CM Admin Model Generator

This Rails generator automatically creates cm_admin configuration files for your models based on the database schema with smart field type inference and automatic model integration.

## Usage

```bash
rails generate cm_admin:model MODEL_NAME
```

### Examples

```bash
# Generate cm_admin config for User model
rails generate cm_admin:model user

# Generate cm_admin config for ApiToken model with trackable
rails generate cm_admin:model api_token --trackable

# Update existing cm_admin file (overwrite)
rails generate cm_admin:model user --update-existing --trackable
```

## Options

### `--update-existing`
Overwrites an existing cm_admin configuration file.

```bash
rails generate cm_admin:model user --update-existing
```

### `--trackable`
Adds `include Trackable` to the model and creates migration for `created_by_id` and `updated_by_id` columns if they don't exist.

```bash
rails generate cm_admin:model user --trackable
```

## What it does

1. **Automatic Rails App Detection**: Automatically finds the Rails application directory in any workspace structure
2. **Analyzes Schema**: Reads your `db/schema.rb` file from the detected Rails app
3. **Extracts Fields**: Automatically detects all columns, types, and constraints
4. **Infers Field Types**: Maps database types to appropriate cm_admin field types:
   - `string` → `:string` (with special handling for email, url, phone)
   - `integer` → `:integer` / `:number`
   - `decimal` → `:decimal` / `:number`
   - `boolean` → `:boolean`
   - `date` → `:date`
   - `datetime` → `:datetime`
   - `text` → `:textarea`
   - `json/jsonb` → `:json`
   - Fields ending in `_id` → `:single_select` (associations)

5. **Generates Configuration**: Creates a complete cm_admin configuration with:
   - **Index Page**: Filters, sortable columns, and display columns
   - **Show Page**: Organized sections with proper field types
   - **New/Edit Forms**: Appropriate input types and validation
   - **Smart Defaults**: Automatic date formatting, boolean displays, etc.

6. **Automatic Model Integration**: 
   - Adds `include CmAdmin::ModelName` to the model file
   - Registers the model in `config/initializers/zcm_admin.rb`

7. **Trackable Support** (when `--trackable` option used):
   - Adds `include Trackable` to the model (before CmAdmin include)
   - Creates migration to add `created_by_id` and `updated_by_id` columns if needed

## Generated File Location

The generator automatically detects the Rails application and creates files in:
- `{detected_app_dir}/app/models/concerns/cm_admin/model_name.rb`

## Features

### Automatic Rails App Detection
- Works in gem workspaces, monorepos, and standard Rails applications
- Automatically finds the Rails app by looking for `config/application.rb`
- No hardcoded paths required

### Automatic Field Type Detection
- **Email fields** → email validation and input type
- **URL fields** → URL input type  
- **Phone fields** → telephone input type
- **Password fields** → password input type
- **Date/Datetime** → proper formatting and date pickers
- **Boolean fields** → toggle switches and Yes/No display
- **Association fields** (`_id` suffix) → select dropdowns

### Smart Filtering
- Automatically creates search filters for string fields
- Adds date range filters for date/datetime columns
- Limits to first 5 string fields to avoid clutter

### Modern Column Configuration
- Uses `sortable_columns` array format instead of deprecated methods
- Shows up to 8 most relevant columns in index
- Excludes internal fields like `id`, `created_at`, `updated_at`
- Properly formats dates and displays booleans

### Form Generation
- Uses appropriate input types for each field
- Marks required fields based on `null: false` constraints
- Adds helper method suggestions for associations
- Excludes sensitive fields like passwords from forms

### Automatic Model Integration
- Adds `include CmAdmin::ModelName` to the model file
- Registers the model in `config.included_models` array
- Prevents duplicate includes and config entries

### Trackable Support
- Adds `include Trackable` before the CmAdmin include
- Creates migration for trackable columns only if needed
- Detects existing `created_by_id`/`updated_by_id` columns

### Idempotent Operations
- Won't duplicate existing includes or config entries
- Won't create unnecessary migrations
- Safe to run multiple times

## Example Output

For a `users` table with:
```ruby
t.string "email", null: false
t.string "first_name"  
t.string "last_name"
t.bigint "cm_role_id"
t.datetime "created_at", null: false
t.datetime "updated_at", null: false
```

The generator creates:

```ruby
module CmAdmin
  module User
    extend ActiveSupport::Concern
    included do
      cm_admin do
        set_icon 'fa fa-circle'
        
        cm_index do
          page_title 'Users'
          
          filter %i[email first_name last_name], :search, placeholder: 'Search'
          filter :created_at, :date, placeholder: 'Created at'
          filter :updated_at, :date, placeholder: 'Updated at'
          
          sortable_columns [
            { column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc' },
            { column: 'first_name', display_name: 'First name' },
            { column: 'last_name', display_name: 'Last name' },
            { column: 'email', display_name: 'Email' }
          ]
          
          column :email
          column :first_name
          column :last_name  
          column :cm_role_name, header: 'Role'
          column :created_at, field_type: :datetime, format: '%d %b, %Y %H:%M'
          column :updated_at, field_type: :datetime, format: '%d %b, %Y %H:%M'
        end
        
        cm_new display_name: 'Add User', page_title: 'Add User', page_description: 'Enter all details to add User' do
          cm_section 'Details' do
            form_field :email, input_type: :email, required: true
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
                                    label: 'Role', placeholder: 'Select Role'
          end
        end
        
        cm_edit page_title: 'Edit User', page_description: 'Enter all details to edit User' do
          cm_section 'Details' do
            form_field :email, input_type: :email, required: true
            form_field :first_name, input_type: :string
            form_field :last_name, input_type: :string
            form_field :cm_role_id, input_type: :single_select, helper_method: :select_options_for_cm_role,
                                    label: 'Role', placeholder: 'Select Role'
          end
        end
      end
    end
  end
end
```

## Trackable Example

When using the `--trackable` option:

1. **Model Integration**: Adds `include Trackable` to the model:
```ruby
class User < ApplicationRecord
  include Trackable          # Added by generator
  include CmAdmin::User     # Added by generator
  # ... existing code
end
```

2. **Migration**: Creates migration if trackable columns don't exist:
```ruby
class AddTrackableToUsers < ActiveRecord::Migration[7.0]
  def change
    add_reference :users, :created_by, null: true, foreign_key: { to_table: :users }
    add_reference :users, :updated_by, null: true, foreign_key: { to_table: :users }
  end
end
```

## Customization

After generation, you can customize the configuration:

1. **Change Icons**: Update `set_icon 'fa fa-circle'` to appropriate icon
2. **Add Custom Fields**: Include computed fields or associations
3. **Modify Filters**: Adjust filter types and options
4. **Custom Sections**: Add custom sections to show pages
5. **Add Actions**: Include custom actions, bulk actions, or imports

## File Structure

```
lib/generators/cm_admin/
├── model_generator.rb              # Main generator logic
└── templates/
    ├── model_config.rb.erb         # ERB template for configuration
    └── add_trackable_to_model.rb.erb # Template for trackable migration
```

## Troubleshooting

### "Could not find schema.rb file"
Ensure you have a `db/schema.rb` file in the detected Rails app. Run:
```bash
rails db:schema:dump
```

### "cm_admin file already exists"
Use the `--update-existing` flag to overwrite:
```bash
rails generate cm_admin:model user --update-existing
```

### "Trackable already included"
The generator detects existing trackable includes and won't duplicate them.

### Generator not found
Make sure the cm_admin gem is properly installed and the generators are loaded in your Rails application.

### No Rails application found
The generator will fallback to using the current directory if no Rails app is detected.

## Complete Workflow

```bash
# 1. Generate cm_admin config with trackable
rails generate cm_admin:model product --trackable

# 2. Run the generated migration (if created)
rails db:migrate

# 3. Start the server
rails s

# 4. Visit /cm_admin/products to see your admin interface
```

The generator provides a complete, production-ready cm_admin configuration with all modern best practices and automatic integrations.

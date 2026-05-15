---
name: add-update-fix-rspec
description: Add, write, update or fix RSpec tests when models, controllers, or schema change.
---

## Notes
- Always read existing specs before generating new ones
- Match repository testing style, helpers, and patterns

## Repository Structure
- **Models**: `app/models/`
- **Controllers**: `app/controllers/cm_admin/`
- **Database**: `db/migrate/`, `db/schema.rb`
- **Factories/Fabricators**: `spec/factories/` or `spec/fabricators/`
- **Specs**: `spec/cm_admin/`, `spec/`

## Detect Factory System
Before updating factories, detect which system the repository uses:
- **FactoryBot**: Files in `spec/factories/` containing `FactoryBot.define`
- **Fabricator**: Files in `spec/fabricators/` containing `Fabricator(:model_name)`

**Rules:**
- Use only the detected system
- Never mix FactoryBot and Fabricator in the same repository

## Handle Migrations and Schema Changes
When a migration is created or modified:
1. Read the migration file
2. Identify new tables, new columns, removed columns
3. Read `db/schema.rb` to confirm the final schema
4. For each detected change:
   - **New table** → check if a model exists in `app/models/`
   - **New column** → update factories and specs
   - **Removed column** → remove references from factories and specs

## Update Model Specs
When a model changes:
1. Read the file in `app/models/{model}.rb`
2. Locate the spec file: `spec/cm_admin/{model_name}_spec.rb`
3. Update specs to match model behavior including:
   - Validations, Associations, Enums, Scopes, Custom methods

**Model spec template:**
See `model-spec-template.rb` for a complete model spec template.

## Update Factories or Fabricators
When new attributes appear in the schema:
1. Update the factory file located at:
   - `spec/factories/{model}.rb` OR
   - `spec/fabricators/{model}.rb`
2. Apply these rules:
   - **Required fields** → add Faker value
   - **Optional fields** → add sensible default
   - **\*_id fields** → add association
   - **Enums** → use default enum value
3. Preserve existing traits and structure

**FactoryBot and Fabricator templates:**
See `factory-template.rb` for FactoryBot and Fabricator templates.

## Update Controller Specs
When a controller changes:
1. Read: `app/controllers/cm_admin/{model}_controller.rb`
2. Locate corresponding spec: `spec/cm_admin/{model}_controller_spec.rb`
3. Identify changes:
   - New actions, Modified action logic, Parameter changes, Filter or search logic
4. Add or update specs for:
   - Success cases, Failure cases

**Controller spec template:**
See `controller-spec-template.rb` for a complete controller spec template.

**Controller spec rules:**
- Include `Devise::Test::ControllerHelpers` for authentication
- Authenticate using `sign_in user`
- Test CRUD actions

## Create Missing Specs
If specs are missing, create:
- `spec/cm_admin/{model}_spec.rb` (see `model-spec-template.rb`)
- `spec/cm_admin/{model}_controller_spec.rb` (see `controller-spec-template.rb`)

Include:
- RSpec describe block
- Devise authentication setup
- CRUD action tests
- Factory usage

If factory does not exist, create one (see `factory-template.rb`).

## Guidelines
- Always read code before generating tests
- Preserve existing spec patterns
- Preserve factory traits
- Update only specs and factories
- Never modify application code
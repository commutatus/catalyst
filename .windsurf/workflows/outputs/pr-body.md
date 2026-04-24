## Summary

Implement a new `:secret` input type for sensitive fields that provides masking in both form inputs and display views.

## Changes

### Core Implementation
- Added `:secret` to `VALID_INPUT_TYPES` in `FormField` model
- Added `:secret` to `VALID_FIELD_TYPES` in `FieldTypeValidation`
- Added `visible_length` attribute to `Field` model for display masking configuration
- Created `cm_secret_field` helper in `FormFieldHelper` for form rendering with password input type
- Added `:secret` case in `FieldDisplayHelper` for masked display in show/index views

### JavaScript Controller
- Created `password_field_controller.js` Stimulus controller for toggle visibility
- Toggles input type between `password` and `text` on button click
- Updates icon between eye and eye-slash based on visibility state

### Styling
- Added `.password-field-wrapper` styles in `_input.scss` for toggle button positioning

### Demo Form
- Added `api_token` field with `:secret` type to demonstrate the feature
- Changed `price` field from `:secret` to `:decimal` (secret fields are for tokens/passwords, not numbers)
- Created migration for `api_token` column

## Behavior

**Form Input:**
- Uses browser-native password masking (type="password")
- Toggle button allows revealing the value
- No partial masking in forms (browser handles it entirely)

**Display View:**
- Masks entire value with asterisks by default
- Supports `visible_length` to show first N characters (e.g., `visible_length: 7` shows "1234567***")
- Converts values to string before masking (handles BigDecimal safely)

## Code Review

Issues found during review:
- ⏭️ Skipped: `visible_length` not added to FormField model (forms use browser masking, don't need partial masking)
- ⏭️ Skipped: Form helper doesn't use `visible_length` (consistent with browser-only masking approach)
- ✅ Fixed: Added untracked files to git

## Testing

Tested with:
- Secret field in edit form - password masking works correctly
- Toggle button - reveals/hides value as expected
- Display view - masking with `visible_length` works correctly
- BigDecimal values - converted to string before masking (no errors)

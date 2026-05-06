## What does this change do?

- Removes the `config/initializers/platform_settings.rb` initializer
- Simplifies platform settings access with a new `platform_setting(slug)` helper method
- Adds request-level caching to prevent duplicate database queries
- Updates login page helpers to use the new platform setting helper
- Ensures real-time updates when platform settings change in the database

## Why is this change needed?

The previous platform settings implementation was complex and had issues:
- Multiple approaches (PLATFORM_SETTINGS hash, Rails config sync, direct DB access) caused confusion
- N+1 query concerns when platform_setting was called multiple times per request
- Inconsistent nil checking and error handling
- Platform setting changes weren't reflecting immediately on the login page

## How were the changes done?

- **Simplified architecture**: Removed complex hash management and Rails config sync
- **Direct database access**: Uses `CmPlatformSetting.find_by(slug: slug)` for current values
- **Request-level caching**: Added `@platform_settings_cache` to prevent duplicate queries within same request
- **Real-time updates**: Cache resets per request, so database changes appear immediately
- **Consistent helper pattern**: Single `platform_setting(slug)` method for all platform setting access

## How was testing done?

- Verified login page loads correctly with new platform setting helper
- Confirmed caching prevents duplicate queries (2 queries per login page view instead of multiple)
- Tested real-time updates by updating platform settings in admin panel
- Validated that changes reflect immediately on login page without server restart
- Checked admin panel performance - no platform setting queries during normal navigation

## AI Code Review Summary

| #   | Severity    | File         | Description | Status     | Notes           |
| --- | ----------- | ------------ | ----------- | ---------- | --------------- |
| 1   | 🟠 Major    | `lib/cm_admin/view_helpers.rb:158` | Potential N+1 query issue | ✅ Fixed   | Added caching to prevent duplicate queries |
| 2   | 🟡 Minor    | `lib/cm_admin/view_helpers.rb:166` | Inconsistent nil checking | ✅ Fixed   | Updated to use `setting&.value.present?` |

- **Total Issues**: 2
- **Fixed**: 2
- **Skipped**: 0

## Anything Else?

- **Performance**: Reduced from potentially multiple queries to exactly 2 queries per login page view
- **Maintainability**: Simplified codebase with single helper method instead of multiple approaches
- **Reliability**: Direct database access ensures consistent behavior and real-time updates

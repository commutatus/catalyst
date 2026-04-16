# Changelog
## [Unreleased]

### feat: Enhanced search functionality with advanced filtering capabilities

- Implemented full-text search across multiple record types
- Added faceted search filters for improved discoverability
- Performance optimization for large datasets (100k+ records)

**Tracked in:** CMAD-165

---

### feat: Improved API response caching and performance optimization

- Implemented Redis-based caching layer for API endpoints
- Reduced average response time by 40% for list operations
- Added cache invalidation strategies for real-time data consistency

**Tracked in:** CMAD-168

---

### fix: Resolved nested field validation issues in form submissions

- Fixed validation errors for deeply nested field structures
- Improved error messaging for complex field validations
- Added comprehensive test coverage for nested form scenarios

**Tracked in:** CMAD-170

---

### feat: Dark mode support and theme customization

- Added system theme detection (prefers-color-scheme)
- Implemented user theme preference persistence
- Created customizable color palette for organizations

**Tracked in:** CMAD-172

---

### docs: Enhanced API documentation and developer guides

- Added OpenAPI 3.0 specification for all public endpoints
- Created migration guide from v5 to v6
- Added best practices guide for field configuration

**Tracked in:** CMAD-174

---

## v6.1.24 (2026-03-25)


### feat: Add permissions import/export functionality for CmRole (#1192)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2026-03-24

---

## v5.7.8 (2026-01-01)


### feat: add unsaved changes confirmation for comment form (#1094)



**Contributed by:** @Mahaveer1141
**Merged:** 2026-01-01

---


### feat: Implement hotwire turbo for index and filters (#1026)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2026-01-01

---


### ci: docusaurus deploy (#1097)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-24

---


### feat: add docs with docusaurus (#1074)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-24

---

## v5.7.6 (2025-12-23)


### feat: add unsaved changes confirmation for form discard and navigation (#1093)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-23

---

## v5.7.5 (2025-12-17)


### Revert fix: use max width for not ellipsis (#1091)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-17

---

## v5.7.4 (2025-12-17)


### fix: use max width for not ellipsis (#1090)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-17

---

## v5.7.2 (2025-12-16)


### Intel Input phone number formatting and saving (#1069)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-12-16

---


### fix: Pushing boolean support for display of boolean field (#1081)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-12-16

---

## v5.7.1 (2025-12-16)


### refactor: Use associated model for enum filter options when available (#1085)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-16

---

## v5.7.0 (2025-12-12)


### feat: Add lexxy with comment and mentions (#1075)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-12

---

## v5.6.79 (2025-12-09)


### fix: Change flash type from :error to :alert for custom action failures (#1080)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-09

---

## v5.6.78 (2025-12-09)


### refactor: Pass form jQuery object directly to validateForm instead of class string (#1079)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-09

---


### Revert feat: Skip form validation for custom action modals in shared scaffolds (#1077)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-08

---

## v5.6.76 (2025-12-08)


### feat: CmDrawer - Auto-set parent association when creating records from drawer forms (#1067)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-08

---

## v5.6.75 (2025-12-08)


### fix: Improve polymorphic association handling in actions associated view (#1076)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-08

---

## v5.6.74 (2025-12-05)


### feat: Add drag and drop functionality for multi file upload field (#1056)



**Contributed by:** @barath46
**Merged:** 2025-12-05

---

## v5.6.73 (2025-12-05)


### refactor: unify field rendering order in admin sections (#1034)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-05

---

## v5.6.72 (2025-12-05)


### fix: Adding btn ghost class giving the bg color (#1061)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-12-05

---

## v5.6.71 (2025-12-02)


### fix: Add display_name field and update associated_model_name label in file import (#1066)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-02

---

## v5.6.70 (2025-12-02)


### feat: Add style attribute support to custom action modal dialog (#1043)

<!-- Categorize the changes made in this PR -->
- Add html attribute support to custom action modal dialog for member custom action modal
- Removed support fro style attribute
- Will need changes in Projects - Breaking change for Modal UI

**Contributed by:** @austinjb32
**Merged:** 2025-12-02

---


### refactor: Extract form validation logic into reusable function and add validation to custom action modal forms (#1055)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-12-02

---

## v5.6.69 (2025-12-01)


### fix: Update FileImport show page title to display ID and filename (#1065)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-01

---


### fix: Use formatted_name instead of model_name.titleize for consistent model display names (#1063)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-12-01

---

## v5.6.68 (2025-12-01)


### fix: Display if added to edit action (#1050)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-12-01

---

## v5.6.67 (2025-11-28)


### fix: use association table name in find action (#1060)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-28

---

## v5.6.66 (2025-11-28)


### refactor: Extract typography styles into dedicated helper file (#1057)



**Contributed by:** @barath46
**Merged:** 2025-11-28

---


### ci: add brakeman security check (#1058)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-28

---

## v5.6.65 (2025-11-27)


### fix: Replace @associated_model with current_model variable and use .presence for nil checks in custom action modal form (#1049)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-27

---

## v5.6.64 (2025-11-25)


### Nested form - Grid column and display type management (#1039)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-25

---

## v5.6.63 (2025-11-25)


### fix:PRO-13134:Make partial and dynamic_fields parameters optional with nil defaults in Section initializer (#1048)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-25

---

## v5.6.62 (2025-11-25)


### feat: Add dynamic fields to sections (#1037)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-25

---

## v5.6.61 (2025-11-21)


### feat: Implement drag and drop functionality for single file uploads (#1040)



**Contributed by:** @barath46
**Merged:** 2025-11-21

---

## v5.6.60 (2025-11-21)


### fix: Add scrollable behavior to custom action modal dialogs (#1044)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-21

---

## v5.6.58 (2025-11-21)


### feat: Add required field indicator to nested table form headers (#1042)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-21

---

## v5.6.57 (2025-11-21)


### feature: Add alert rendering support to custom action modal form (#1041)

<!-- Categorize the changes made in this PR -->
- Add alert rendering support to custom action modal form

**Contributed by:** @austinjb32
**Merged:** 2025-11-21

---

## v5.6.56 (2025-11-20)


### feat: Add touch support for row actions in table and clean up styles. (#1035)



**Contributed by:** @barath46
**Merged:** 2025-11-20

---

## v5.6.55 (2025-11-19)


### feat: add I18n translation support for labels, section names, and navigation items (#1038)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-19

---

## v5.6.54 (2025-11-19)


### style: enhance auth form styling and error messages (#1000)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-19

---

## v5.6.53 (2025-11-17)


### fix: on db create fails because of error (#1036)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-17

---

## v5.6.52 (2025-11-14)


### feat:PRO-12624: improve loading button states and styling consistency (#1023)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-14

---

## v5.6.51 (2025-11-14)


### fix: only show viewable columns in preference popup (#1024)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-14

---

## v5.6.49 (2025-11-14)


### Redirect to the nested form based on the action value (#1032)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-14

---


### fix: Edit action to be displayed based on the permission (#1030)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-14

---

## v5.6.48 (2025-11-14)


### feat: PRO-11195 - add alert_type parameter for custom and bulk actions (#1029)



**Contributed by:** @git-pranavr
**Merged:** 2025-11-14

---


### feat: Index table actions dropdown and scroll improvements. (#1031)



**Contributed by:** @barath46
**Merged:** 2025-11-14

---

## v5.6.46 (2025-11-13)


### Intel Input Dropdown UI issue inside nested table (#1025)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-13

---


### File upload preview changes (#1018)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-13

---


### feat: PRO-12533 - update migration checker and make it more robust (#997)



**Contributed by:** @git-pranavr
**Merged:** 2025-11-12

---

## v5.6.45 (2025-11-11)


### feat: standardize action button labels to 'Add' and 'Edit' (#1019)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-11

---

## v5.6.44 (2025-11-10)


### fix: nested form select on new entry (#1021)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-11-10

---

## v5.6.43 (2025-11-08)


### Removed colspan, as it merges the other columns (#1022)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-08

---

## v5.6.42 (2025-11-07)


### fix: prevent default form submission behavior in custom form submit handler (#1020)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-07

---

## v5.6.41 (2025-11-06)


### Nested table with grid view support (#1010)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-06

---

## v5.6.40 (2025-11-06)


### fix: each with index fix (#1017)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-06

---

## v5.6.39 (2025-11-06)


### Serial number printing changes (#1016)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-06

---

## v5.6.38 (2025-11-06)


### Nested form serial number improvement (#1014)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-11-06

---

## v5.6.37 (2025-11-06)


### feat: add default filter values with URL persistence for resource filtering (#981)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-06

---

## v5.6.36 (2025-11-06)


### fix: PRO-12619 - fix permission page (#1013)



**Contributed by:** @git-pranavr
**Merged:** 2025-11-06

---

## v5.6.35 (2025-11-05)


### feat: Standardize navbar and modal component styling (#1011)



**Contributed by:** @barath46
**Merged:** 2025-11-05

---

## v5.6.34 (2025-11-04)


### feat: add loading spinner to custom form submit button and select2 initialization (#1008)

<!-- Categorize the changes made in this PR -->
- feat: add loading spinner to custom form submit button and select2 initialization

**Contributed by:** @austinjb32
**Merged:** 2025-11-04

---

## v5.6.33 (2025-11-04)


### feat: PRO-12770: add plus icons to action buttons in admin UI (#1007)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-04

---

## v5.6.32 (2025-11-03)


### style:PRO-12751: adjust alert banner layout spacing (#1006)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-03

---

## v5.6.31 (2025-11-03)


### fix: enhance custom action visibility logic and policy checks (#1004)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-11-03

---


### fix:PRO-12745: Display form section title only when name exists (#1005)

<!-- Categorize the changes made in this PR -->
- Modified form section title rendering logic to check for presence of section_name before displaying
- Added explicit check for section_name.present? to prevent rendering empty titles

**Contributed by:** @austinjb32
**Merged:** 2025-11-03

---

## v5.6.27 (2025-10-30)


### Moving a tag for the entire div (#1001)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-10-30

---

## v5.6.26 (2025-10-29)


### fix: add support for collection-based custom actions in modal forms (#989)

<!-- Categorize the changes made in this PR -->
- Added conditional logic to handle collection-based routes in custom action modal forms

**Contributed by:** @austinjb32
**Merged:** 2025-10-29

---

## v5.6.24 (2025-10-29)


### feat: improve Select2 dropdown handling in modals (#992)

<!-- Categorize the changes made in this PR -->
- Added event handler for modal show to properly reinitialize Select2 dropdowns in dynamic modals

**Contributed by:** @austinjb32
**Merged:** 2025-10-29

---

## v5.6.23 (2025-10-29)


### feat: add conditional display for nested fields and tables (#999)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-29

---

## v5.6.22 (2025-10-29)


### style: Conditionally render action column header. (#995)



**Contributed by:** @barath46
**Merged:** 2025-10-29

---

## v5.6.21 (2025-10-28)


### fix: added missed field_type (#994)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-10-28

---

## v5.6.20 (2025-10-28)


### Logo size changes (#993)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-10-28

---

## v5.6.18 (2025-10-28)


### refactor: improve navigation helper code readability and update on active state (#991)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-28

---

## v5.6.17 (2025-10-28)


### fix: Manage Columns doesn't work when filters or sort are applied (#990)

<!-- Categorize the changes made in this PR -->
- fix for manage column which are not working cause of multiple instance creation due to updating of partial during sort and filter updates.

**Contributed by:** @austinjb32
**Merged:** 2025-10-28

---


### refactor: add field type validation on field and column (#987)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-27

---

## v5.6.16 (2025-10-27)


### chore: enable html in link text for easy icon use (#985)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-27

---

## v5.6.15 (2025-10-24)


### Logo on sign in and sidebar fixes (#983)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-10-24

---


### feat: PRO-10406 - added no_wrap argument to columns (#977)



**Contributed by:** @git-pranavr
**Merged:** 2025-10-23

---

## v5.6.14 (2025-10-23)


### refactor: Implement conditional display logic for sort columns and filters (#979)

<!-- Categorize the changes made in this PR -->
 - Added Display if for Filter and Sort

**Contributed by:** @austinjb32
**Merged:** 2025-10-23

---

## v5.6.13 (2025-10-21)


### Button group added to form submit button. (#974)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-10-21

---

## v5.6.12 (2025-10-15)


### feat: add dsl attribute for disabling add on nested index (#973)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-15

---

## v5.6.10 (2025-10-09)


### fix: PRO-12273 - dependent dropdown for nested fields (#968)



**Contributed by:** @git-pranavr
**Merged:** 2025-10-08

---

## v5.6.9 (2025-10-08)


### fix: Delete button was not visible fix (#966)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-10-08

---

## v5.6.8 (2025-10-08)


### fix: fix platform intializer (#970)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-08

---

## v5.6.7 (2025-10-08)


### refactor: update nested section UI (#969)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-08

---

## v5.6.6 (2025-10-08)


### feat: add platform settings with key-value management and admin UI (#963)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-10-08

---


### feat: CmAdmin Logo Issue Fix  (#961)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-10-02

---

## v5.6.5 (2025-09-26)


### fix: sort on has many association (#965)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-26

---

## v5.6.4 (2025-09-25)


### feat: group collection actions in navbar dropdown with icons on Index (#960)

<!-- Categorize the changes made in this PR -->
- Added Icons to Page mode of Custom Action Button
- Added Grouped Dropdown of Action on Index Page

**Contributed by:** @austinjb32
**Merged:** 2025-09-25

---

## v5.6.3 (2025-09-25)


### feat:move alert banner from model to action and banner hierarchy (#949)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-09-25

---

## v5.6.2 (2025-09-25)


### fix: PRO-12040: auto-expand permission sections based on existing role permissions (#962)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @austinjb32
**Merged:** 2025-09-25

---

## v5.6.1 (2025-09-23)


### fix: add all permission to associated tab (#959)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-23

---

## v5.6.0 (2025-09-22)


### Translation using I18n active record (#943)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-09-22

---

## v5.5.6 (2025-09-18)


### Fix: policy scope selection logic in permissions form (#958)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-18

---

## v5.5.5 (2025-09-17)


### refactor: improve file export UI and error handling with better status tracking (#957)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-17

---

## v5.5.4 (2025-09-16)


### fix: column issue (#956)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-16

---


### refactor: update policy scope resolution for custom actions and improve associated model handling (#914)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-16

---


### refactor: enhance kanban view with new features. (#932)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-16

---


### tests: PRO-7449 - add test for form_field and show page (#945)



**Contributed by:** @git-pranavr
**Merged:** 2025-09-15

---


### ci: remove rebase flag from git pull in gem release workflow (#955)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-15

---

## v5.5.3 (2025-09-15)


### fix: reorder git operations to pull latest changes before bumping gem… (#954)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-15

---


### fix: pipeline issue (#953)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-15

---


### fix: gemfile lock (#952)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-15

---


### fix: add fetch-depth: 0 to checkout action for complete git history (#951)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-15

---


### fix: use correct model name for custom action path generation in modal form (#950)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-15

---


### Redirect as link with custom action (#915)



**Contributed by:** @anbublacky
**Merged:** 2025-09-12

---


### feat:PRO-10200:  add icon support for custom action groups (#910)



**Contributed by:** @austinjb32
**Merged:** 2025-09-12

---


### refactor: extract select filter options logic into dedicated method and add enum support (#937)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-12

---

## v5.5.1 (2025-09-12)


### feat: add auto filter generation for columns with skip option (#935)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-11

---

## v5.5.0 (2025-09-11)


### feat: Permissions page UI improvements. (#941)



**Contributed by:** @barath46
**Merged:** 2025-09-11

---

## v5.4.55 (2025-09-10)


### Duplicate row Item issue fix. (#940)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @anbublacky
**Merged:** 2025-09-10

---

## v5.4.54 (2025-09-08)


### fix: datetime field format handling and parse string values (#944)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-08

---


### fix: add missing require for open-uri in CmAdminMailer (#946)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-08

---

## v5.4.53 (2025-09-04)


### fix: skip exported_by_id single select, it's hardcoded User which might not be available like AIESEC (#939)



**Contributed by:** @Mahaveer1141
**Merged:** 2025-09-04

---

## v5.4.52 (2025-09-03)


### fix:Updated fix for unknown successful method, by replacing it with successful_records (#938)

- Fixed Error with Successful method on Bulk Action

**Contributed by:** @austinjb32
**Merged:** 2025-09-03

---


### fix: PRO-11583 - upcase url and id in field labels (#934)



**Contributed by:** @git-pranavr
**Merged:** 2025-09-02

---


### tests: PRO-7452 - added tests for roles and permissions (#931)



**Contributed by:** @git-pranavr
**Merged:** 2025-08-29

---

## v5.4.51 (2025-08-29)


### refactor: improve changelog handling with better error handling (#929)

<!-- Categorize the changes made in this PR -->
- Updated PR Changelog Scripts and Release gem script

**Contributed by:** @austinjb32
**Merged:** 2025-08-29

---

## v5.4.50 (2025-08-28)


### docs: improve email docs (#928)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @mikevic
**Merged:** 2025-08-28

---


### docs: improve email docs (#928)

<!-- Categorize the changes made in this PR -->

**Contributed by:** @mikevic
**Merged:** 2025-08-28

---


## v5.4.48 (2025-08-27)


### feat: improve Slack release notification formatting with markdown processing [TEST] (#925)

- improve Slack release notification formatting with markdown processing [TEST]

**Contributed by:** @austinjb32
**Merged:** 2025-08-27

---


### feat: improve Slack release notification formatting with markdown processing [TEST] (#925)

- improve Slack release notification formatting with markdown processing [TEST]

**Contributed by:** @austinjb32
**Merged:** 2025-08-27

---


## v5.4.47 (2025-08-27)


### Feat:PRO-11522: Upcasing Env Prefix - TEST (#924)

<!-- Categorize the changes made in this PR -->
- Updated ENV Prefix to be upcased [TEST]

**Contributed by:** @austinjb32
**Merged:** 2025-08-27

---


### Feat:PRO-11522: Upcasing Env Prefix - TEST (#924)

<!-- Categorize the changes made in this PR -->
- Updated ENV Prefix to be upcased [TEST]

**Contributed by:** @austinjb32
**Merged:** 2025-08-27

---


## v5.4.45 (2025-08-27)


### Feat:PRO-11522: Upcasing Env Prefix - TEST (#923)

<!-- Categorize the changes made in this PR -->
- Updated ENV Prefix to be upcased

**Contributed by:** @austinjb32
**Merged:** 2025-08-27

---


### Feat:PRO-11522: Upcasing Env Prefix - TEST (#923)

<!-- Categorize the changes made in this PR -->
- Updated ENV Prefix to be upcased

**Contributed by:** @austinjb32
**Merged:** 2025-08-27

---


## v5.4.43 (2025-08-25)


### Chore: Release Workflow Changes - TEST  (#920)

* Added bold headings for **version numbers**.
* Improved spacing and readability in Slack blocks.
* Updated button labels for better clarity.

**Contributed by:** @austinjb32
**Merged:** 2025-08-25

---


### Chore: Release Workflow Changes - TEST  (#920)

* Added bold headings for **version numbers**.
* Improved spacing and readability in Slack blocks.
* Updated button labels for better clarity.

**Contributed by:** @austinjb32
**Merged:** 2025-08-25

---


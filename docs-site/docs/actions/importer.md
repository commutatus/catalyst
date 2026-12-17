---
title: Importer
sidebar_label: 📥 Importer
description: Import CSV and Excel files into a model with importable and Catalyst::BaseImporter.
sidebar_position: 5
doc_type: feature
---

# Importer

`importable` adds an import page to a model. Uploaded CSV, TSV, XLS or XLSX files are processed in the background by an importer class, usually a `Catalyst::BaseImporter` subclass.

## Quick example

```ruby
catalyst do
  importable class_name: "UserImporter", importer_type: :default_importer, sample_file_path: "/user_import.csv"
end
```

```ruby title="app/importers/user_importer.rb"
class UserImporter < Catalyst::BaseImporter
  def self.required_headers = %w[email name]

  private

  def process_row(row, _line_number)
    User.create!(email: row[:email], name: row[:name])
  end
end
```

## Options

Add `importable` inside the model's `catalyst` configuration:

```ruby
catalyst do
  importable class_name: 'UserImporter',
             importer_type: :default_importer,
             sample_file_path: '/user_import.csv'
end
```

| Option               | Required | Description                                                                                                      |
| -------------------- | -------- | ---------------------------------------------------------------------------------------------------------------- |
| `class_name`         | Yes      | Importer class initialized by Catalyst.                                                                          |
| `importer_type`      | Yes      | Use `:default_importer` for a `Catalyst::BaseImporter` subclass or `:custom_importer` for a standalone importer. |
| `sample_file_path`   | No       | Public path to a sample file shown on the import page.                                                           |
| `route_type`         | No       | `:collection` by default; use `:member` to import against one record.                                            |
| `display_if`         | No       | Lambda controlling whether the import action is visible.                                                         |
| `page_configuration` | No       | Import page settings such as `title`, `description`, and `submit_button_text`.                                   |

The uploaded file is stored as a `Catalyst::FileImport` and processed asynchronously by `FileImportProcessorJob`. The importer class must be autoloadable and accept `file_import:` in its initializer.

## Permissions

Opening the import page and uploading a file both need the model's **Import** permission, set on the role's Permissions tab. With `route_type: :member`, the record must also be inside that permission's scope, and a request without a record is denied. Users without it are sent to the access-denied page, and no file import is created.

A model with `override_policy` isn't managed from the Permissions tab, so its own policy must define `import?`. Without it, nobody can import:

```ruby
class Catalyst::InvoicePolicy < ApplicationPolicy
  def import?
    user.finance_manager?
  end
end
```

### Importing roles and permissions

The **Import** permission on Role lets a user grant any role, including their own, any permission, so give it only to administrators. Each row must name a model, an action and a scope that the role's Permissions tab offers. Other rows are reported as failed, and the valid rows are still imported.

## Limits

Files over 20 MB, and file types other than CSV, TSV, XLS and XLSX, are rejected on upload. An import also stops at 50,000 rows, or before it starts if an XLSX file is over 200 MB once unzipped. Change these with [`import_limits`](../customization/configuration.md#import_limits).

When an import reaches the row limit, the rows before it stay imported and the status is `:partial_success`. With `use_transaction?`, nothing is imported and the status is `:failed`.

Custom importers only get the file size and file type checks. They must limit rows and unzipped size themselves.

## Writing an importer

The base importer provides file download, CSV/TSV/XLS/XLSX parsing, header validation, blank-row skipping, value trimming, per-row error capture, counters, and import status calculation.

Create an importer and implement `process_row`:

```ruby
class UserImporter < Catalyst::BaseImporter
  def self.required_headers
    %w[email name]
  end

  private

  def process_row(row, _line_number)
    User.create!(email: row[:email], name: row[:name])
  end

  def identifier_for(row)
    row[:email]
  end
end
```

- **`required_headers`** — **Optional**. Lists headers that must exist in the first row. Header matching is exact.
- **`process_row(row, line_number)`** — Runs once for each non-blank row. `row` supports string and symbol keys. Return a truthy value for success; raise an error or return `nil`/`false` for failure.
- **`identifier_for(row)`** — **Optional**. Returns the value shown beside a failed row; the default is `-`.

Without transactions, the importer continues after a failed row. Successful rows remain committed and the final status is `:partial_success` when at least one other row succeeds.

### Run the whole import in a transaction

Transactions are disabled by default. Opt in by overriding `use_transaction?`:

```ruby
class UserImporter < Catalyst::BaseImporter
  def self.required_headers
    %w[email name]
  end

  def self.use_transaction?
    true
  end

  private

  def process_row(row, _line_number)
    User.create!(email: row[:email], name: row[:name])
  end

  def identifier_for(row)
    row[:email]
  end
end
```

When enabled, all rows run inside one `ActiveRecord::Base.transaction`. The first failed row stops processing and rolls back database changes made earlier in that transaction. The failed row is still included in the import error report.

Use a transaction only when the import must be atomic. Keep it disabled for partial imports or when processing large files where a long-running transaction is undesirable. Transactions only cover database work participating in the same Active Record transaction; files, API calls, jobs, and other external side effects are not rolled back.

## Recipes

### Keep a fully custom importer

Use `:custom_importer` to retain the previous standalone approach. Catalyst does not require inheritance and does not control parsing or transactions:

```ruby
catalyst do
  importable class_name: 'UserImporter', importer_type: :custom_importer, sample_file_path: '/user_import.csv'
end
```

The custom class must satisfy this interface:

```ruby
class UserImporter
  InvalidRow = Struct.new(:line_number, :identifier, :errors)

  attr_reader :invalid_rows, :success_count, :row_count

  def initialize(file_import:)
    @file_import = file_import
    Current.user = file_import.added_by
    @invalid_rows = []
    @success_count = 0
    @row_count = 0
  end

  def run!
    # Download and process @file_import.import_file here.
  rescue StandardError => e
    @invalid_rows << InvalidRow.new(1, '-', e.message)
  end

  def import_status
    return :success if invalid_rows.empty?
    # use partial_success with success_count and row_count if required.

    :failed
  end
end
```

The processor expects:

- **`initialize(file_import:)`** — Receives the persisted `Catalyst::FileImport` containing the uploaded `import_file` attachment.
- **`run!`** — Performs the import.
- **`invalid_rows`** — Returns objects exposing `line_number`, `identifier`, and `errors`.
- **`import_status`** — Optional. Return `:success`, `:partial_success`, or `:failed`. Without it, Catalyst returns `:success` when `invalid_rows` is empty and `:failed` otherwise.

A custom importer is responsible for file parsing, header validation, error handling, cleanup, transactions, and status semantics. Use it when the base importer's row-oriented workflow does not fit the import.

## Related

- [Bulk actions](./bulk-actions.md)
- [Generators](../reference/generators.md#file-import-improvement-generator)

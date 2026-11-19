---
title: Date Format
sidebar_label: 📅 Date Format
description: Set how dates and date-times are shown in date pickers across cm-admin.
sidebar_position: 7
---

# Date Format

Set the format the date and date-time pickers show across cm-admin. The pickers are built on the [Bootstrap 6 Datepicker](https://getbootstrap.com/).

## Quick example

```ruby title="config/initializers/cm_admin.rb"
CmAdmin.configure do |config|
  config.display_date_format = "Y/m/d"
  config.display_datetime_format = "Y/m/d H:i"
end
```

## Options

| Option                    | Default           | Description                                                         |
| ------------------------- | ----------------- | ------------------------------------------------------------------- |
| `display_date_format`     | `"M d, Y"`        | Format of the date shown in date, date-time and date range pickers. |
| `display_datetime_format` | `"M d, Y, h:i K"` | No longer used by the pickers; see below.                           |

They are exposed to JavaScript as `window.cmAdminConfig.displayDateFormat` and `window.cmAdminConfig.displayDateTimeFormat`.

Date-time fields show the date in `display_date_format` next to a native time input (`HH:MM`). The Bootstrap 6 Datepicker can't pick times, so `display_datetime_format` no longer affects the pickers.

The formats only change what the picker shows. The value the form submits is always ISO: `YYYY-MM-DD` for dates, `YYYY-MM-DDTHH:MM` for date-times, a UTC timestamp (`YYYY-MM-DDTHH:MM:00Z`) for date-time fields with a `timezone:` option, and `YYYY-MM-DD to YYYY-MM-DD` for date range filters.

### Format tokens

The tokens match the ones flatpickr used, so existing formats keep working. Prefix a character with `\\` to print it literally.

| Token | Output    | Token | Output            |
| ----- | --------- | ----- | ----------------- |
| `d`   | `05`      | `H`   | `14` (24-hour)    |
| `j`   | `5`       | `h`   | `2` (12-hour)     |
| `J`   | `5th`     | `G`   | `02` (12-hour)    |
| `D`   | `Tue`     | `i`   | `07` (minutes)    |
| `l`   | `Tuesday` | `S`   | `09` (seconds)    |
| `M`   | `Aug`     | `s`   | `9` (seconds)     |
| `F`   | `August`  | `K`   | `AM` / `PM`       |
| `m`   | `08`      | `w`   | `2` (day of week) |
| `n`   | `8`       | `U`   | Unix timestamp    |
| `Y`   | `2026`    | `y`   | `26`              |

To format values on index and show pages, use the `format` option of [`column`](./columns.md) or [`field`](./show-fields.md) (a Ruby [`strftime`](https://ruby-doc.org/3.4/Time.html#method-i-strftime) string such as `"%d %b, %Y"`).

## Recipes

### Limit the selectable dates

Add `data-min-date` / `data-max-date` (ISO `YYYY-MM-DD`, or `today`) to the field:

```ruby
form_field :published_at, input_type: :date, html_attrs: { data: { max_date: "today" } }
```

### Allow dates far in the past or future

The year grid spans 50 years either side of the current year. Set `data-default-year-selector` to widen it to 1900–2199, and add `data-min-date` / `data-max-date` if the field needs a narrower range:

```ruby
form_field :birth_date, input_type: :date,
                        html_attrs: { data: { default_year_selector: true, max_date: Date.current.iso8601 } }
```

## Related

- [Form fields](./form-fields.md)
- [Configuration](../customization/configuration.md)

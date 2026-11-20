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
  config.display_date_format = "%d/%m/%Y"
  config.display_datetime_format = "%d/%m/%Y %H:%M"
end
```

## Options

| Option                    | Default                   | Description                                              |
| ------------------------- | ------------------------- | -------------------------------------------------------- |
| `display_date_format`     | `"%b %-d, %Y"`            | Format of the date shown in date and date range pickers. |
| `display_datetime_format` | `"%b %-d, %Y, %-l:%M %p"` | Format of the date and time shown in date-time pickers.  |

They are exposed to JavaScript as `window.cmAdminConfig.displayDateFormat` and `window.cmAdminConfig.displayDateTimeFormat`.

Date-time pickers add hour and minute controls below the calendar, and stay open after a day is picked so the time can be set. The format's hour token sets their clock: 24-hour for `%H` or `%k` without `%I`, `%l`, `%p` or `%P`, otherwise 12-hour. A date-time form field can override the format with `datetime_format` (rendered as the input's `data-datetime-format`):

```ruby
form_field :starts_at, input_type: :date_time, datetime_format: "%b %-d, %Y %-l:%M %p"
```

The formats only change what the picker shows. The value the form submits is always ISO: `YYYY-MM-DD` for dates, a UTC timestamp (`YYYY-MM-DDTHH:MM:00Z`) for date-times, and `YYYY-MM-DD to YYYY-MM-DD` for date range filters.

### Format tokens

The pickers use Ruby's `strftime` tokens — the same syntax the `format` option of [`column`](./columns.md) and [`field`](./show-fields.md) uses — so one format string can drive both the pickers and the rendered values.

| Token     | Output    | Token | Output         |
| --------- | --------- | ----- | -------------- |
| `%Y`      | `2026`    | `%H`  | `14` (24-hour) |
| `%y`      | `26`      | `%k`  | ` 9` (24-hour) |
| `%m`      | `08`      | `%I`  | `02` (12-hour) |
| `%d`      | `05`      | `%l`  | ` 2` (12-hour) |
| `%e`      | ` 5`      | `%M`  | `07` (minutes) |
| `%a`      | `Tue`     | `%S`  | `09` (seconds) |
| `%A`      | `Tuesday` | `%p`  | `AM` / `PM`    |
| `%b`/`%h` | `Aug`     | `%P`  | `am` / `pm`    |
| `%B`      | `August`  | `%%`  | `%`            |

Flags: `-` removes padding (`%-d` → `5`), `_` pads with spaces, `0` with zeros, `^` upcases (`%^b` → `AUG`) and `#` changes case (`%#p` → `pm`). `%F`, `%T`, `%R`, `%D` and `%r` work too.

Text typed into a picker is read with the same format, so `10/03/2024` is 10 March for `"%d/%m/%Y"`. ISO dates (`2026-08-06`) are always accepted, and a date-time picker also accepts a date on its own, keeping the time it had.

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

## Upgrading from flatpickr

The pickers used to be flatpickr; they're now Bootstrap 6's Datepicker. Check these changes when upgrading.

### Formats use strftime tokens

Both format settings and a form field's `datetime_format` now take Ruby `strftime` tokens. Old flatpickr formats are not converted: they show as literal text.

```ruby
# Before
config.display_date_format = "d/m/Y"
config.display_datetime_format = "d/m/Y H:i"

# After
config.display_date_format = "%d/%m/%Y"
config.display_datetime_format = "%d/%m/%Y %H:%M"
```

| flatpickr | strftime | flatpickr | strftime |
| --------- | -------- | --------- | -------- |
| `d`       | `%d`     | `H`       | `%H`     |
| `j`       | `%-d`    | `h`       | `%-l`    |
| `D`       | `%a`     | `G`       | `%I`     |
| `l`       | `%A`     | `i`       | `%M`     |
| `M`       | `%b`     | `S`       | `%S`     |
| `F`       | `%B`     | `K`       | `%p`     |
| `m`       | `%m`     | `Y`       | `%Y`     |
| `n`       | `%-m`    | `y`       | `%y`     |

The defaults changed from `"M d, Y"` and `"M d, Y, h:i K"` to `"%b %-d, %Y"` and `"%b %-d, %Y, %-l:%M %p"`, so days are no longer zero-padded (`Aug 6, 2026`).

### Forms submit ISO values

Date fields submit `YYYY-MM-DD` instead of `DD-MM-YYYY`, and date-time fields submit a UTC timestamp (`YYYY-MM-DDTHH:MM:00Z`) instead of `DD-MM-YYYY HH:MM`. Rails parses both into date and time attributes, but code that parses the raw params itself must change:

```ruby
# Before
Date.strptime(params[:event][:starts_on], "%d-%m-%Y")

# After
Date.iso8601(params[:event][:starts_on])
```

Date-time fields without a `timezone:` option are shown in the browser's timezone and submitted as UTC, so the saved time no longer depends on the server's `Time.zone`.

### flatpickr is removed

- `data-controller="flatpickr"`, its targets and the `.flatpickr-*` classes are gone. Use `data-controller="datepicker"`, or keep rendering inputs with `data-behaviour="date-only"` or `"date-time"`, which still get a picker.
- The engine no longer pins `flatpickr`, `flatpickr-year-select-plugin`, `date-fns`, `moment` or `daterangepicker`. Host JavaScript that imports them must pin them in the app's `config/importmap.rb`.
- Custom CSS targeting `.flatpickr-calendar` should target `[data-vc="calendar"]`.

## Related

- [Form fields](./form-fields.md)
- [Configuration](../customization/configuration.md)

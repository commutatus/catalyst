# CmAdmin Application Date and Date-Time Display Format Configuration

## Overview

This helps to configure the default display date and date-time formats throughout the cm-admin interface. You can now specify the formats in your configuration, and they will be reflected in all date and date-time pickers.

---

## 1. Configuration Options

Add the following options in your `zcm_admin.rb` (typically in an initializer):

```ruby
CmAdmin.configure do |config|
  # ...other config options...

  # Set the display format for dates
  config.display_date_format = 'd-m-Y'

  # Set the display format for date-times
  config.display_datetime_format = 'd-m-Y H:i'
end
```

**Defaults:**  
- `display_date_format`: `'d-m-Y'`
- `display_datetime_format`: `'d-m-Y H:i'`

You may change these to any format supported by [flatpickr](https://flatpickr.js.org/formatting/).

---

## 2. How it Works

- The configured formats are exposed as JavaScript variables (`window.cmAdminConfig.displayDateFormat` and `window.cmAdminConfig.displayDateTimeFormat`) in the admin layout.
- These variables are used by the date and date-time pickers (using flatpickr) to determine how dates are displayed to users.

---

## 3. Implementation Details

### Rails View (`app/views/layouts/cm_admin.html.slim`)

A script block is injected to define the configuration:

```slim
script
  | window.cmAdminConfig = {
  |   displayDateFormat: "#{j CmAdmin.config.display_date_format}",
  |   displayDateTimeFormat: "#{j CmAdmin.config.display_datetime_format}"
  | };
```

### JavaScript (`app/assets/javascripts/cm_admin/modules/scaffolds.js`)

The flatpickr initialization now uses the configured formats:

```javascript
flatpickr(el, {
  altInput: true,
  altInputClass: "field-control",
  dateFormat: 'd-m-Y', // for date
  altFormat: window.cmAdminConfig.displayDateFormat, // for date
  // or
  dateFormat: 'd-m-Y H:i', // for date-time
  altFormat: window.cmAdminConfig.displayDateTimeFormat, // for date-time
  allowInput: !el.hasAttribute("readonly"),
  // ...
});
```

---

## 4. Usage Example

If you want to change the date format to `Y/m/d` and the datetime format to `Y/m/d H:i`, update your initializer:

```ruby
CmAdmin.configure do |config|
  config.display_date_format = 'Y/m/d'
  config.display_datetime_format = 'Y/m/d H:i'
end
```

These formats will now be used throughout the admin interface for all date and date-time pickers.

---

## 5. Notes

- Make sure the formats provided are compatible with flatpickr's formatting options.
- If not set, the default formats are `'d-m-Y'` for dates and `'d-m-Y H:i'` for date-times.

---

## 6. References

- [flatpickr Date Formatting Docs](https://flatpickr.js.org/formatting/)
- [Ruby Date and Time Formats](https://ruby-doc.org/3.4/Time.html#method-i-strftime)
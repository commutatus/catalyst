module DatepickerHelpers
  # Picks a date through Bootstrap's Datepicker API, like a date click would.
  # `value` is YYYY-MM-DD, "YYYY-MM-DD HH:MM" for datetime fields, or
  # "YYYY-MM-DD to YYYY-MM-DD" for date range filters.
  def set_date(field_id, value)
    date, time = value.split(" ", 2)
    dates = value.include?(" to ") ? [value.sub(" to ", ":")] : [date]
    time = nil if value.include?(" to ")

    page.execute_script(<<~JS, field_id, dates, time)
      const [fieldId, dates, time] = arguments;
      const field = document.getElementById(fieldId);
      if (!field) throw new Error(`Date field #${fieldId} not found`);

      // The calendar is built on first open, as when a user clicks the field.
      field.click();
      const picker = bootstrap.Datepicker.getOrCreateInstance(field);
      picker.setSelectedDates(dates);
      const event = new Event("change.bs.datepicker", { bubbles: true });
      if (time) event.time = time;
      field.dispatchEvent(event);
      picker.hide();
    JS
  end
end

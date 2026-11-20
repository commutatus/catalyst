module DatepickerHelpers
  def browser_timezone
    page.evaluate_script("Intl.DateTimeFormat().resolvedOptions().timeZone")
  end

  # The UTC value a date-time field submits for a time picked in the browser's timezone.
  def utc_submitted(year, month, day, hour, minute)
    Time.find_zone(browser_timezone).local(year, month, day, hour, minute).utc.strftime("%Y-%m-%dT%H:%M:00Z")
  end

  # Picks "YYYY-MM-DD", "YYYY-MM-DD HH:MM" or "YYYY-MM-DD to YYYY-MM-DD" as a user would.
  def set_date(field_id, value)
    if value.include?(" to ")
      dates = [value.sub(" to ", ":")]
    else
      date, time = value.split(" ", 2)
      dates = [date]
    end

    page.execute_script(<<~JS, field_id, dates, time)
      const [fieldId, dates, time] = arguments;
      const field = document.getElementById(fieldId);
      if (!field) throw new Error(`Date field #${fieldId} not found`);

      field.click();
      const picker = bootstrap.Datepicker.getOrCreateInstance(field);
      picker.setSelectedDates(dates);
      field.dispatchEvent(new Event("change.bs.datepicker", { bubbles: true }));
      if (time) {
        const host = field.closest("[data-controller~='datepicker']");
        window.Stimulus.getControllerForElementAndIdentifier(host, "datepicker").setTime(time);
      }
      picker.hide();
    JS
  end
end

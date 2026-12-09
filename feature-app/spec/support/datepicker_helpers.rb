module DatepickerHelpers
  # The datepicker Stimulus controller of the visible `input`, in page JavaScript.
  DATEPICKER_CONTROLLER_JS = <<~JS.strip
    window.Stimulus.getControllerForElementAndIdentifier(input.closest('[data-controller~="datepicker"]'), "datepicker")
  JS

  # Types an ISO value into the datepicker's visible input, e.g. "2026-10-20"
  # or "2026-10-20T14:30", so its change handler serializes the hidden value.
  def set_datepicker_date(field_id, date_string)
    eventually do
      ready = page.execute_script(<<~JS)
        const input = document.getElementById("#{field_id}");
        if (!input) throw new Error("Datepicker input not found for field ##{field_id}");
        if (!#{DATEPICKER_CONTROLLER_JS}?.calendar) return false;
        input.value = "#{date_string}";
        input.dispatchEvent(new Event("change", { bubbles: true }));
        return true;
      JS
      expect(ready).to eq(true)
    end
  end
end

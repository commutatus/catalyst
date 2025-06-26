module FlatpickrHelpers
  def set_flatpickr_date(field_id, date_string)
    page.execute_script(<<~JS)
      const hidden = document.getElementById("#{field_id}");
      const fp =
        (hidden._flatpickr && hidden._flatpickr) ||
        (hidden.nextElementSibling &&
          hidden.nextElementSibling._flatpickr &&
          hidden.nextElementSibling._flatpickr);

      if (!fp) {
        throw new Error("Flatpickr instance not found for field ##{field_id}");
      }

      fp.setDate("#{date_string}", true);
    JS
  end
end

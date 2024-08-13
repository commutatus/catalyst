# Hide or Show Section Module

This module provides methods for hiding form sections and fields with HTML attributes.

## Method: Using HTML Attributes and JavaScript for Form Section

### Ruby: Form Section Definition

This Ruby code snippet defines a form section for "Private Van" with several fields.

```ruby
cm_section 'Private Van', html_attrs: { "data-behaviour" => "private_van-section"} do
  form_field :transport_vehicle_number, input_type: :string, label: 'Vehicle Number'
  form_field :transport_vehicle_in_charge, input_type: :string, label: 'Vehicle In Charge'
  form_field :transport_vehicle_in_charge_phone, input_type: :integer, label: 'Vehicle In Charge Phone'
end
```

### JavaScript: Visibility Toggle

This JavaScript code manages the visibility of the "Private Van" section based on a condition.

```javascript
$(document).on("turbo:load", function() {
  $(document).on('change', 'select[data-behaviour="transport_type-select"]', handleTransportTypeChange);
});

function handleTransportTypeChange(event) {
  // Get the section element by its data attribute
  var section = $('div[data-behaviour="private_van-section"]');
  
  // Get the selected value
  var selectedValue = $(event.target).val();
  
  // Toggle the visibility based on the condition
  if (selectedValue !== "private_van") {
    section.addClass('hidden');
  } else {
    section.removeClass('hidden');
  }
}
```
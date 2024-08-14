# Listing Items in a Dropdown 🔽

This document provides details on various methods used in our project. Each method is explained with its purpose and usage examples.

## Method 1: Using Collection for Transport Type

The `cm_section` method is used to define a form section with fields and custom HTML attributes. The example below demonstrates how to create a section with a single-select field using collection array.

```ruby
cm_section 'Mode Of Transport' do
  form_field :transport_type_id, input_type: :single_select, 
  collection: :mode_of_transport
end
```

💡Note: You need to set mode_transport array like this:

```ruby
mode_of_transport = [['Vehicle','vehicle'],['Bike', 'bike']]
```

## Method 2: Custom Action for Transport Type

The `cm_section` method is used to define a form section with fields and custom HTML attributes. The example below demonstrates how to create a section with a single-select field using a custom action.


```ruby
custom_action name: 'transport_type',  route_type: :collection, verb: 'get', path: '/transport_type', display_type: :route do
transport_type = Constant.where(type: :transport_type).all.map { |item| [item.full_name, item.id] }
  {
    fields: [
      {
        target_type: :select,
        target_value: {
          table: 'student',
          field_name: 'transport_type_id',
          field_value: transport_type
        }
      }
    ]
  }
end
```

💡Note: This needs to be added as a trigger variable for populating the fields:

```ruby
form_field :route_id, input_type: :single_select, target: { action_name: :fetch_transport_type }
```

## Method 3: Using Helper Method for Form Field

The `cm_section` method is used to define a form section with fields and custom HTML attributes. The example below demonstrates how to create a section with a single-select field using a helper method.

```ruby
cm_section 'Mode Of Transport' do
  form_field :transport_type_id, input_type: :single_select, 
  helper_method: :mode_of_transport_method
end
```

💡Note: This should be defined in the helper module:

```ruby
def mode_of_transport_method
  Constant.where(type:"transport_type").all.map { |item| [item.full_name, item.id] }
end
```
FactoryBot.define do
  sequence :catalyst_extension_key do |n|
    "ext_factory_#{n}"
  end

  factory :catalyst_extension, class: "Catalyst::Extension" do
    kind { "custom_action" }
    target_model { "User" }
    key { generate(:catalyst_extension_key) }
    label { "Edit name" }
    settings { {fields: %w[first_name last_name]} }
  end
end

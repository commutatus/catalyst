FactoryBot.define do
  factory :ct_permission, class: "Catalyst::Permission" do
    action_name { "index" }
    action_display_name { "index" }
    ar_model_name { "User" }
    scope_name { "all" }
    ct_role
  end
end

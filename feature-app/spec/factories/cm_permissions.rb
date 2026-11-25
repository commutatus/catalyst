FactoryBot.define do
  factory :cm_permission, class: "Catalyst::Permission" do
    action_name { "index" }
    action_display_name { "index" }
    ar_model_name { "User" }
    scope_name { "all" }
    cm_role
  end
end

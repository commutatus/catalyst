FactoryBot.define do
  factory :ct_form_draft, class: "Catalyst::FormDraft" do
    association :owner, factory: :user
    form_id { SecureRandom.uuid }
    ar_model_name { "DemoForm" }
    ar_action_name { "new" }
    record_id { "new" }
    data { {} }
    attachments { {} }
    step_index { 0 }
  end
end

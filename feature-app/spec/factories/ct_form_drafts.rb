FactoryBot.define do
  factory :ct_form_draft do
    association :owner, factory: :user
    ar_model_name { 'DemoForm' }
    ar_action_name { 'new' }
    record_id { 'new' }
    data { {} }
    attachments { {} }
    error_report { {} }
  end
end

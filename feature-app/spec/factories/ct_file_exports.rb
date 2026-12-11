FactoryBot.define do
  factory :ct_file_export, class: "Catalyst::FileExport" do
    associated_model_name { "DemoForm" }
    action_name { "export" }
    status { :queued }
    association :exported_by, factory: :admin_user
    expires_at { 1.day.from_now }
    params { {"class_name" => "DemoForm", "action_name" => "index"} }
    url { "/catalyst/demo_forms" }
    export_type { :default_export }

    trait :in_progress do
      status { :in_progress }
    end

    trait :success do
      status { :success }
      completed_at { Time.current }
    end

    trait :default_export do
      export_type { :default_export }
    end

    trait :failed do
      status { :failed }
      completed_at { Time.current }
      error_report { {"error_message" => "Something went wrong"} }
    end
  end
end

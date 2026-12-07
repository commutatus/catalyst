FactoryBot.define do
  factory :catalyst_workflow, class: "Catalyst::Workflow" do
    name { "Published forms" }
    description { "Weekly list of published demo forms" }
    cron_string { "0 9 * * 4" }
    time_zone { "Asia/Kolkata" }
    association :owner, factory: :user
    definition_json do
      {
        "target_model" => "DemoForm",
        "steps" => [
          {"kind" => "query", "filters" => {"status" => ["published"]}, "columns" => %w[name status]},
          {"kind" => "deliver", "channel" => "email"}
        ]
      }.to_json
    end
  end
end

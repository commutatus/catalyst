FactoryBot.define do
  factory :ct_scheduled_query, class: "Catalyst::ScheduledQuery" do
    name { "Scheduled query #{SecureRandom.hex(4)}" }
    steps { [{"tool" => "demo_form_list", "arguments" => {}}] }
    cron_string { "0 9 * * *" }
  end
end

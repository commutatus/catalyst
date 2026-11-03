FactoryBot.define do
  factory :ct_bot_artifact do
    association :ct_bot_message
    kind { :question }
    payload do
      {
        "question" => "Which option do you prefer?",
        "options" => [{"label" => "Option A", "description" => "First option"},
          {"label" => "Option B", "description" => "Second option"}],
        "multi_select" => false
      }
    end

    trait :multi_select do
      payload do
        {
          "question" => "Which options do you prefer?",
          "options" => [{"label" => "Option A"}, {"label" => "Option B"}, {"label" => "Option C"}],
          "multi_select" => true
        }
      end
    end

    trait :closed do
      closed_at { Time.current }
      response { {"selected" => ["Option A"]} }
    end
  end
end

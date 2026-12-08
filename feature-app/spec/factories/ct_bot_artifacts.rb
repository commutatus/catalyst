FactoryBot.define do
  factory :ct_bot_artifact, class: "Catalyst::BotArtifact" do
    association :ct_bot_message
    kind { :question }
    payload do
      {
        "questions" => [{
          "question" => "Which option do you prefer?",
          "options" => [{"label" => "Option A", "description" => "First option"},
            {"label" => "Option B", "description" => "Second option"}],
          "type" => "single_select"
        }]
      }
    end

    trait :multi_select do
      payload do
        {
          "questions" => [{
            "question" => "Which options do you prefer?",
            "options" => [{"label" => "Option A"}, {"label" => "Option B"}, {"label" => "Option C"}],
            "type" => "multi_select"
          }]
        }
      end
    end

    trait :text do
      payload do
        {"questions" => [{"question" => "What should the form be called?", "type" => "text"}]}
      end
    end

    trait :multiple_questions do
      payload do
        {
          "questions" => [
            {"question" => "Which option do you prefer?", "type" => "single_select",
             "options" => [{"label" => "Option A"}, {"label" => "Option B"}]},
            {"question" => "What should the form be called?", "type" => "text"}
          ]
        }
      end
    end

    trait :optional_select do
      payload do
        {
          "questions" => [{
            "question" => "Which option do you prefer?", "type" => "single_select", "is_required" => false,
            "options" => [{"label" => "Option A"}, {"label" => "Option B"}]
          }]
        }
      end
    end

    trait :mixed_requirement do
      payload do
        {
          "questions" => [
            {"question" => "Which option do you prefer?", "type" => "single_select",
             "options" => [{"label" => "Option A"}, {"label" => "Option B"}]},
            {"question" => "Any extra notes?", "type" => "text", "is_required" => false}
          ]
        }
      end
    end

    trait :confirmation do
      kind { :confirmation }
      payload do
        {"tool_calls" => [{"id" => "call_1", "name" => "demo_form_create", "arguments" => {"name" => "Bot Form", "age" => 30}}]}
      end
    end

    trait :closed do
      closed_at { Time.current }
      response { {"answers" => [{"selected" => ["Option A"]}]} }
    end
  end
end

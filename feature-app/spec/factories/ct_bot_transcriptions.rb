FactoryBot.define do
  factory :ct_bot_transcription, class: "Catalyst::BotTranscription" do
    association :user
    request_id { SecureRandom.uuid }
    status { :pending }

    after(:build) do |transcription|
      transcription.audio.attach(
        io: StringIO.new("fake audio bytes"),
        filename: "recording.webm",
        content_type: "audio/webm"
      )
    end

    trait :success do
      status { :success }
      text { Faker::Lorem.sentence }
      completed_at { Time.current }
    end

    trait :failed do
      status { :failed }
      error_message { "Couldn't transcribe the recording." }
      completed_at { Time.current }
    end
  end
end

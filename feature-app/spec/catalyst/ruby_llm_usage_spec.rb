require "rails_helper"

RSpec.describe Catalyst::RubyLlmUsage, type: :request do
  include Warden::Test::Helpers

  let(:ct_role) { FactoryBot.create(:ct_role) }
  let(:user) { FactoryBot.create(:user, ct_role:) }
  let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }

  def usage(**attributes)
    described_class.create!(operation: "chat", provider: "openrouter", model: "test", status: "succeeded", **attributes)
  end

  before { allow(Catalyst::BotTranscriptionJob).to receive(:perform_later) }

  it "scopes usages to the user who made the request" do
    own = [usage(owner: user), usage(chat: conversation), usage(owner: FactoryBot.create(:ct_bot_transcription, user:))]
    usage(owner: FactoryBot.create(:user))
    usage(chat: FactoryBot.create(:ct_bot_conversation))
    usage

    expect(described_class.for_user(user)).to match_array(own)
    expect(described_class.for_user(nil)).to be_empty
  end

  it "hides other users' usages from a role with the User Only scope" do
    Catalyst::Permission.find_or_initialize_by(ct_role_id: ct_role.id, ar_model_name: described_class.name, action_name: "show")
      .update!(scope_name: "only_current_user")
    own = usage(chat: conversation, owner: user)
    other = usage(chat: FactoryBot.create(:ct_bot_conversation))
    login_as(user, scope: :user)

    get "/catalyst/ruby_llm_usages/#{own.id}"
    expect(response).to have_http_status(:ok)

    expect { get "/catalyst/ruby_llm_usages/#{other.id}" }.to raise_error(ActiveRecord::RecordNotFound)
  end

  it "deletes saved request payloads with the purge task" do
    saved = usage(owner: user)
    saved.request_payload.attach(io: StringIO.new("{}"), filename: "payload.json", content_type: "application/json")
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalyst:ai:purge_request_payloads")
    task = Rake::Task["catalyst:ai:purge_request_payloads"].tap(&:reenable)

    expect { task.invoke }.to output(/Deleted 1 request payload/).to_stdout
    expect(described_class.find(saved.id).request_payload).not_to be_attached
  end
end

require "rails_helper"

RSpec.describe "Catalyst AI channels", type: :channel do
  include ActiveSupport::Testing::TimeHelpers

  # Rails 8.2 subscribes through a real connection, which rspec-rails can't infer from a channel spec.
  self._connection_class = ApplicationCable::Connection

  let(:ct_role) { FactoryBot.create(:ct_role, is_catalyst_ai_enabled: true) }
  let(:user) { FactoryBot.create(:user, ct_role:) }
  let(:conversation) { FactoryBot.create(:ct_bot_conversation, user:) }

  shared_examples "a stream for one user" do
    it "streams to the user the token was signed for" do
      subscribe(stream: token)

      expect(subscription).to be_confirmed
      assert_has_stream(stream_name)
    end

    it "rejects a forged or expired token" do
      subscribe(stream: "forged")
      expect(subscription).to be_rejected

      token
      travel(Catalyst::UserBoundStream::TOKEN_LIFETIME + 1.minute) { subscribe(stream: token) }
      expect(subscription).to be_rejected
    end

    it "rejects the token once the user loses access to Catalyst AI" do
      token
      ct_role.update!(is_catalyst_ai_enabled: false)

      subscribe(stream: token)

      expect(subscription).to be_rejected
    end

    context "when the connection identifies its user" do
      self._connection_class = Class.new(ActionCable::Connection::Base) { identified_by :current_user }

      it "rejects a connection that belongs to another user" do
        stub_connection(current_user: FactoryBot.create(:user, ct_role:))
        subscribe(stream: token)
        expect(subscription).to be_rejected

        stub_connection(current_user: user)
        subscribe(stream: token)
        expect(subscription).to be_confirmed
      end
    end
  end

  describe Catalyst::CtBotChannel do
    tests described_class

    let(:token) { described_class.signed_stream(conversation) }
    let(:stream_name) { described_class.broadcasting_for_conversation(conversation.id) }

    it_behaves_like "a stream for one user"
  end

  describe Catalyst::CtBotUnreadChannel do
    tests described_class

    let(:token) { described_class.signed_stream(user) }
    let(:stream_name) { described_class.broadcasting_for(user.id) }

    it_behaves_like "a stream for one user"
  end

  describe Catalyst::CtBotTranscriptionChannel do
    tests described_class

    let(:token) { described_class.signed_stream(user) }
    let(:stream_name) { described_class.broadcasting_for(user.id) }

    it_behaves_like "a stream for one user"
  end
end

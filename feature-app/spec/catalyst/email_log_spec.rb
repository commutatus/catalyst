require "rails_helper"

RSpec.describe Catalyst::EmailLog, type: :model do
  describe "recipient status customisation" do
    let(:email_log) do
      described_class.create!(message_id: "msg-1", subject: "Hi", to: [{email: "user@example.com", status: "processing"}])
    end

    around do |example|
      Catalyst::Customisation::EmailLog.class_eval do
        def after_recipient_status_update(email:, new_status:)
          update_column(:subject, "hooked-#{email}-#{new_status}")
        end
      end
      example.run
    ensure
      Catalyst::Customisation::EmailLog.class_eval do
        remove_method :after_recipient_status_update
        def after_recipient_status_update(email:, new_status:)
        end
      end
    end

    it "runs the overridden hook when a recipient's status transitions" do
      email_log.update_recipient_delivery_status(email: "user@example.com", new_status: "hard_bounce")

      expect(email_log.reload.subject).to eq("hooked-user@example.com-hard_bounce")
    end

    it "does not run the overridden hook when the transition is rejected" do
      email_log.update!(to: [{email: "user@example.com", status: "clicked"}])

      email_log.update_recipient_delivery_status(email: "user@example.com", new_status: "delivered")

      expect(email_log.reload.subject).to eq("Hi")
    end

    it "does not run the overridden hook for a non-matching recipient" do
      email_log.update_recipient_delivery_status(email: "other@example.com", new_status: "hard_bounce")

      expect(email_log.reload.subject).to eq("Hi")
    end
  end
end

require "rails_helper"

RSpec.describe CmAdmin::NotificationChannel, type: :channel do
  let(:user) { FactoryBot.create(:admin_user) }

  it "streams the user's, their role's and the everyone broadcasts" do
    subscribe(stream: described_class.signed_stream(user))

    expect(subscription).to be_confirmed
    expect(subscription).to have_stream_from(described_class::EVERYONE_BROADCASTING)
    expect(subscription).to have_stream_from(described_class.broadcasting_for(user))
    expect(subscription).to have_stream_from(described_class.broadcasting_for(user.cm_role))
  end

  it "rejects a tampered or missing stream token" do
    subscribe(stream: "forged")
    expect(subscription).to be_rejected

    subscribe
    expect(subscription).to be_rejected
  end

  it "broadcasts the rendered toast to the recipient's stream" do
    notification = CmNotification.create!(recipient: user, title: "Export ready", level: :success)

    expect { notification.deliver }
      .to have_broadcasted_to(described_class.broadcasting_for(user))
      .with(hash_including("id" => notification.id, "html" => a_string_including("cm-notification--success", "Export ready")))
  end

  it "broadcasts to everyone when the notification has no recipient" do
    notification = CmNotification.create!(title: "Maintenance tonight")

    expect { notification.deliver }.to have_broadcasted_to(described_class::EVERYONE_BROADCASTING)
  end
end

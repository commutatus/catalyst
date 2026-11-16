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
      .with(hash_including("id" => notification.id, "display" => "toast",
        "html" => a_string_including("cm-notification--success", "Export ready")))
  end

  it "broadcasts a banner as an escaped alert" do
    notification = CmNotification.create!(recipient: user, title: "<b>Maintenance</b>", body: "<i>Tonight</i>",
      level: :warning, display: :banner, link: "/cm_admin", link_text: "Details")

    html = described_class.payload_for(notification)[:html]

    expect(html).to include("alert theme-warning", "&lt;b&gt;Maintenance&lt;/b&gt;", "&lt;i&gt;Tonight&lt;/i&gt;")
    expect(html).to include(%(<a class="alert-link" href="/cm_admin">Details</a>))
  end

  it "sends the waiting notifications on subscribe and when the page asks for them" do
    notification = CmNotification.create!(recipient: user, title: "Export ready")
    allow(CmNotification).to receive(:pending_for).with(user).and_return([notification])

    subscribe(stream: described_class.signed_stream(user))
    perform(:pending)

    expect(transmissions.map { |payload| payload["id"] }).to eq([notification.id, notification.id])
  end

  it "records that the user has seen a notification, once" do
    notification = CmNotification.create!(recipient: user, title: "Export ready")
    subscribe(stream: described_class.signed_stream(user))

    expect { 2.times { perform(:seen, id: notification.id) } }.to change(notification.receipts.where(user:), :count).by(1)
  end

  it "broadcasts to everyone when the notification has no recipient" do
    notification = CmNotification.create!(title: "Maintenance tonight")

    expect { notification.deliver }.to have_broadcasted_to(described_class::EVERYONE_BROADCASTING)
  end
end

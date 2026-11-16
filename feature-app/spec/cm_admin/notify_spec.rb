require "rails_helper"

RSpec.describe "CmAdmin.notify" do
  let(:user) { FactoryBot.create(:admin_user) }

  it "stores a notification for the user's next page load without broadcasting it" do
    expect {
      CmAdmin.notify(user, title: "Export ready", display: :banner)
    }.not_to have_broadcasted_to(CmAdmin::NotificationChannel.broadcasting_for(user))

    expect(CmNotification.last).to have_attributes(display: "banner", expires_at: be_within(1.minute).of(7.days.from_now))
  end

  it "also broadcasts the notification to the user with realtime: true" do
    expect {
      CmAdmin.notify(user, title: "Export ready", body: "42 rows", type: :success, link: "/cm_admin", realtime: true)
    }.to change(CmNotification, :count).by(1)
      .and have_broadcasted_to(CmAdmin::NotificationChannel.broadcasting_for(user))

    expect(CmNotification.last).to have_attributes(recipient: user, title: "Export ready", body: "42 rows",
      level: "success", display: "toast", link: "/cm_admin")
  end

  it "stores one notification without a recipient for :everyone" do
    expect {
      CmAdmin.notify(:everyone, title: "Maintenance tonight", realtime: true)
    }.to change(CmNotification, :count).by(1)
      .and have_broadcasted_to(CmAdmin::NotificationChannel::EVERYONE_BROADCASTING)

    expect(CmNotification.last.recipient).to be_nil
  end

  it "raises on an invalid notification instead of dropping it" do
    expect { CmAdmin.notify(user, title: "") }.to raise_error(ActiveRecord::RecordInvalid)
  end
end

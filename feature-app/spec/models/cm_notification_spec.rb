require "rails_helper"

RSpec.describe CmNotification do
  it "requires a title" do
    expect(described_class.new(title: nil)).not_to be_valid
  end

  it "accepts paths and http(s) URLs as links, and no link at all" do
    ["/cm_admin/users/1", "https://example.com/report", nil].each do |link|
      expect(described_class.new(title: "Report", link:)).to be_valid
    end
  end

  describe ".pending_for" do
    let(:user) { FactoryBot.create(:admin_user) }
    let(:other_user) { FactoryBot.create(:admin_user) }

    it "returns unexpired notifications for the user, their role and everyone" do
      mine = described_class.create!(recipient: user, title: "Mine")
      for_role = described_class.create!(recipient: user.cm_role, title: "Role")
      for_everyone = described_class.create!(title: "Everyone")
      described_class.create!(recipient: other_user, title: "Someone else's")
      described_class.create!(recipient: user, title: "Expired", expires_at: 1.minute.ago)

      expect(described_class.pending_for(user)).to contain_exactly(mine, for_role, for_everyone)
    end

    it "leaves out notifications the user has seen, but not ones only others have seen" do
      seen = described_class.create!(title: "Seen")
      seen_by_other = described_class.create!(title: "Seen by someone else")
      seen.seen_by(user)
      seen_by_other.seen_by(other_user)

      expect(described_class.pending_for(user)).to contain_exactly(seen_by_other)
    end
  end

  it "rejects links with other schemes" do
    notification = described_class.new(title: "Report", link: "javascript:alert(1)")

    expect(notification).not_to be_valid
    expect(notification.errors[:link]).to be_present
  end

  it "rejects a link smuggled past the scheme check with a newline" do
    notification = described_class.new(title: "Report", link: "/ok\njavascript:alert(1)")

    expect(notification).not_to be_valid
  end

  describe ".prune_expired!" do
    let(:user) { FactoryBot.create(:admin_user) }

    it "deletes expired notifications and their receipts only" do
      expired = described_class.create!(recipient: user, title: "Old", expires_at: 1.minute.ago)
      expired.seen_by(user)
      fresh = described_class.create!(recipient: user, title: "New")
      fresh.seen_by(user)

      expect { described_class.prune_expired! }.to change(described_class, :count).by(-1)
        .and change(CmNotificationReceipt, :count).by(-1)
      expect(described_class.all).to contain_exactly(fresh)
    end
  end
end

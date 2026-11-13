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

  it "rejects links with other schemes" do
    notification = described_class.new(title: "Report", link: "javascript:alert(1)")

    expect(notification).not_to be_valid
    expect(notification.errors[:link]).to be_present
  end
end

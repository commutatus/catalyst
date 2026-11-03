require "rails_helper"

RSpec.describe CmAdmin::Ui::StatusTagComponent do
  it "defaults to the gray badge" do
    render_inline(described_class.new(label: "DRAFT"))

    expect(page).to have_css("span.status-tag.cm-badge-gray", text: "DRAFT")
  end

  it "uses the built-in colour classes" do
    render_inline(described_class.new(label: "APPROVED", color: :green))

    expect(page).to have_css("span.status-tag.cm-badge-green", text: "APPROVED")
  end

  it "prefers a custom badge class from the column definition" do
    render_inline(described_class.new(label: "VIP", color: :green, badge_class: "my-badge"))

    expect(page).to have_css("span.status-tag.my-badge")
    expect(page).to have_no_css(".cm-badge-green")
  end

  it "adds an info tooltip only when helper text is present" do
    render_inline(described_class.new(label: "APPROVED", helper_text: "Approved by finance"))
    expect(page).to have_css(".status-helper-icon[data-bs-toggle='tooltip'][data-bs-title='Approved by finance']")

    render_inline(described_class.new(label: "APPROVED", helper_text: ""))
    expect(page).to have_no_css(".status-helper-icon")
  end

  it "rejects unknown colours" do
    expect { described_class.new(label: "X", color: :pink) }.to raise_error(ArgumentError, /color must be one of/)
  end
end

require "rails_helper"

RSpec.describe Catalyst::UI::Select::Chip::Component do
  it "renders a chip with a dismiss icon" do
    render_inline(described_class.new(label: "Draft", value: "draft"))

    expect(page).to have_css(".chip[data-bs-value='draft']", text: "Draft")
    expect(page).to have_css(".chip .chip-dismiss[aria-label='Remove'] i.fa-xmark")
  end

  it "stringifies boolean values" do
    render_inline(described_class.new(label: "No", value: false))

    expect(page).to have_css(".chip[data-bs-value='false']", text: "No")
  end
end

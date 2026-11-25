require "rails_helper"

RSpec.describe Catalyst::UI::Loading::Component do
  it "renders a spinner" do
    render_inline(described_class.new)

    expect(page).to have_css(".cm-loading[role='status'] .fa-spinner")
  end

  it "renders optional text" do
    render_inline(described_class.new(text: "Loading…"))

    expect(page).to have_css(".cm-loading", text: "Loading…")
  end
end

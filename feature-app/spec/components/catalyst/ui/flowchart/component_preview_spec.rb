require "rails_helper"

RSpec.describe Catalyst::UI::Flowchart::ComponentPreview do
  described_class.examples.each do |example|
    it "renders the #{example} preview" do
      render_preview(example, from: described_class)

      expect(page).to have_css("[data-controller='flowchart']")
    end
  end
end

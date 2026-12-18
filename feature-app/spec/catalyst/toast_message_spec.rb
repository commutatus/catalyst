require "rails_helper"

RSpec.describe Catalyst::ViewHelpers, type: :helper do
  before { helper.extend(described_class) }

  describe "#toast_message" do
    def toast_for(type)
      Capybara.string(helper.toast_message("Saved", type))
    end

    it "maps Rails flash keys to themes" do
      {"notice" => "info", "success" => "success", "alert" => "danger", "error" => "danger", "warning" => "warning"}.each do |flash_key, theme|
        expect(toast_for(flash_key)).to have_css(".toast.theme-#{theme}", text: "Saved")
      end
    end

    it "shows an info toast for a flash key without a theme" do
      expect(toast_for("custom")).to have_css(".toast.theme-info", text: "Saved")
      expect(toast_for(:error_message)).to have_css(".toast.theme-info")
    end

    it "shows an info toast when the type is nil" do
      expect(toast_for(nil)).to have_css(".toast.theme-info", text: "Saved")
    end
  end
end

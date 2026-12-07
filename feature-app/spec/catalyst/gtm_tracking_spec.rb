require "rails_helper"

RSpec.describe "GTM tracking data layer" do
  describe "#tracking_platform" do
    let(:helper) do
      Class.new do
        include Catalyst::ViewHelpers

        attr_accessor :request
      end.new
    end

    def platform_for(user_agent)
      helper.request = double(user_agent: user_agent)
      helper.tracking_platform
    end

    it "returns ios for the Hotwire Native iOS shell" do
      expect(platform_for("Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Hotwire Native iOS; Turbo Native iOS;")).to eq("ios")
    end

    it "returns android for the Hotwire Native Android shell" do
      expect(platform_for("Mozilla/5.0 (Linux; Android 15; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Mobile Safari/537.36 Hotwire Native Android; Turbo Native Android;")).to eq("android")
    end

    it "returns web for a desktop browser" do
      expect(platform_for("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36")).to eq("web")
    end

    it "returns web when there is no user agent" do
      expect(platform_for(nil)).to eq("web")
    end
  end

  describe "layouts/shared/_gtm_head", type: :view do
    around do |example|
      original = Catalyst.config.enable_tracking
      Catalyst.config.enable_tracking = true
      example.run
    ensure
      Catalyst.config.enable_tracking = original
    end

    before do
      view.extend(Catalyst::ViewHelpers)
      allow(view).to receive(:current_user).and_return(nil)
      controller.request.user_agent = "Mozilla/5.0 Hotwire Native Android; Turbo Native Android;"
    end

    it "pushes catalystVersion and platform to the data layer" do
      render partial: "layouts/shared/gtm_head"

      expect(rendered).to include(%("catalystVersion":"#{Catalyst::VERSION}"))
      expect(rendered).to include(%("platform":"android"))
    end
  end
end

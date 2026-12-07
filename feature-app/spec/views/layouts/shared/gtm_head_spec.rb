require "rails_helper"

RSpec.describe "layouts/shared/_gtm_head", type: :view do
  let(:user) { instance_double(User, id: 42) }
  let(:signed_in_user) { user }

  around do |example|
    original_tracking = Catalyst.config.enable_tracking
    original_project_name = Catalyst.config.project_name
    Catalyst.config.enable_tracking = true
    Catalyst.config.project_name = "Acme </script>"
    example.run
  ensure
    Catalyst.config.enable_tracking = original_tracking
    Catalyst.config.project_name = original_project_name
  end

  before do
    user = signed_in_user
    view.extend(Catalyst::ViewHelpers)
    view.define_singleton_method(:current_user) { user }
  end

  def pushed_data
    rendered[/dataLayer\.push\((\{.*?\})\);/, 1].then { |json| JSON.parse(json) }
  end

  it "pushes the dataLayer values before the GTM loader" do
    render partial: "layouts/shared/gtm_head"

    expect(rendered).to include("googletagmanager.com/gtm.js")
    expect(rendered.index("dataLayer.push(")).to be < rendered.index("googletagmanager.com/gtm.js")
  end

  it "sends a project-prefixed userId when signed in" do
    render partial: "layouts/shared/gtm_head"

    expect(pushed_data).to eq("projectName" => "[TEST] Acme </script>", "userId" => "Acme </script>:42")
  end

  it "escapes the values so they cannot close the script tag" do
    render partial: "layouts/shared/gtm_head"

    expect(rendered.scan("</script>").size).to eq(2)
  end

  context "when nobody is signed in" do
    let(:signed_in_user) { nil }

    it "leaves userId out" do
      render partial: "layouts/shared/gtm_head"

      expect(pushed_data).to eq("projectName" => "[TEST] Acme </script>")
    end
  end

  context "when tracking is disabled" do
    before { Catalyst.config.enable_tracking = false }

    it "renders nothing" do
      render partial: "layouts/shared/gtm_head"

      expect(rendered.strip).to be_empty
    end
  end
end

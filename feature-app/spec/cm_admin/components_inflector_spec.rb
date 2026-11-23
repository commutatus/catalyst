require "rails_helper"

RSpec.describe Catalyst::ComponentsInflector do
  subject(:inflector) { described_class.new(Rails::Autoloaders::Inflector) }

  it "camelizes a ui folder inside catalyst as UI" do
    expect(inflector.camelize("ui", "/gem/app/components/catalyst/ui")).to eq("UI")
  end

  it "leaves the host app's own ui folders alone" do
    expect(inflector.camelize("ui", "/host/app/components/ui")).to eq("Ui")
    expect(inflector.camelize("ui", "/host/app/components/admin/ui")).to eq("Ui")
  end

  it "delegates everything else to the wrapped inflector" do
    expect(inflector.camelize("info_tooltip", "/gem/app/components/catalyst/ui/info_tooltip")).to eq("InfoTooltip")
    expect(inflector.camelize("component", "/gem/app/components/catalyst/ui/button/component.rb")).to eq("Component")
  end

  it "is installed on the main autoloader, so the components resolve" do
    expect(Rails.autoloaders.main.inflector).to be_a(described_class)
    expect(Catalyst::UI::Button::Component).to be < Catalyst::ApplicationComponent
  end
end

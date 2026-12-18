require "rails_helper"

RSpec.describe "Escaping of values in views", type: :helper do
  before { helper.extend(Catalyst::ViewHelpers) }

  def swatch(color)
    field = Catalyst::Models::Field.new(:theme_color, field_type: :color_picker)
    Nokogiri::HTML.fragment(helper.show_field_value(DemoForm.new(theme_color: color), field)).at_css(".color-shade-box")
  end

  it "shows a swatch for a colour and not for other CSS" do
    ["#0d6efd", "red", "rgb(1, 2, 3)", "hsl(120deg 50% 50% / 0.5)"].each { |color| expect(swatch(color)).to be_present, color }
    ["red; position: fixed", "url(https://example.com/a)"].each { |color| expect(swatch(color)).to be_nil, color }
  end

  it "keeps the login image inside its url()" do
    allow(Catalyst::PlatformSettings).to receive(:fetch).with("login-layout", anything).and_return("split_screen")
    allow(Catalyst::PlatformSettings).to receive(:fetch).with("login-image", nil).and_return('/a.png"); color: red; x: ("')

    expect(helper.ct_auth_style_for("split_screen")).to eq('background-image: url("/a.png%22); color: red; x: (%22");')
  end

  it "escapes a form field's error" do
    record = DemoForm.new
    record.errors.add(:name, "can't be <b>x</b>")
    field = Catalyst::Models::FormField.new(:name, :string, label: "Name")
    form = ActionView::Helpers::FormBuilder.new("demo_form", record, helper, {})

    error = Nokogiri::HTML.fragment(helper.set_form_field(record, form, field)).at_css(".invalid-feedback")

    expect(error.text).to eq("Name can't be <b>x</b>")
  end

  it "escapes a failed transition's error" do
    action = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions.find { |entry| entry.name == "status_to_submitted" }
    claim = ExpenseClaim.new
    claim.errors.add(:base, "<b>x</b>")

    expect(action.error_message.call(claim, claim.errors)[:body]).to eq("&lt;b&gt;x&lt;/b&gt;")
  end
end

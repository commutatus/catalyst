require "rails_helper"

RSpec.describe CmAdmin::UI::Alert::Component do
  it "renders the banner inside a Bootstrap alert of the given type" do
    render_inline(described_class.new(header: "Saved", body: "All good", type: :success))

    expect(page).to have_css(".alert.alert-success .alert-banner-header", text: "Saved")
    expect(page).to have_css(".alert-banner-text p", text: "All good")
    expect(page).to have_css(".alert-banner-icon i.fa-circle-check")
  end

  it "falls back to the info icon for types without their own icon" do
    render_inline(described_class.new(header: "Note", type: :primary))

    expect(page).to have_css(".alert.alert-primary .alert-banner-icon i.fa-circle-info")
  end

  it "renders header and body as HTML, as the alert DSL allows" do
    render_inline(described_class.new(header: "<em>Hi</em>", body: "<strong>Locked</strong>"))

    expect(page).to have_css(".alert-banner-header em", text: "Hi")
    expect(page).to have_css(".alert-banner-text strong", text: "Locked")
  end

  it "uses block content as the body" do
    render_inline(described_class.new(header: "Export")) { "Only selected rows" }

    expect(page).to have_css(".alert-banner-text", text: "Only selected rows")
  end

  it "merges html attributes onto the wrapper" do
    render_inline(described_class.new(header: "Export", class: "mb-3", id: "export-alert"))

    expect(page).to have_css("div#export-alert.alert.alert-info.mb-3")
  end

  it "renders only the banner body without the wrapper" do
    render_inline(described_class.new(header: "Flash", wrapper: false))

    expect(page).to have_no_css(".alert")
    expect(page).to have_css(".alert-banner-body")
  end

  it "builds from an alert DSL model" do
    alert = CmAdmin::Models::Alert.new(header: "Heads up", body: "Body", type: :warning, html_attrs: {class: "mt-2"})
    render_inline(described_class.from_model(alert))

    expect(page).to have_css(".alert.alert-warning.mt-2 i.fa-triangle-exclamation")
  end
end

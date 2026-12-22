require "rails_helper"

RSpec.describe Catalyst::UI::Alert::Component do
  it "renders the banner inside a Bootstrap alert of the given type" do
    render_inline(described_class.new(header: "Saved", body: "All good", type: :success))

    expect(page).to have_css(".alert.theme-success > .alert-banner-icon i.fa-circle-check")
    expect(page).to have_css(".alert.theme-success > .alert-banner-content p.alert-heading", text: "Saved")
    expect(page).to have_css(".alert-banner-content .alert-banner-text", text: "All good")
  end

  it "falls back to the info icon for types without their own icon" do
    render_inline(described_class.new(header: "Note", type: :primary))

    expect(page).to have_css(".alert.theme-primary .alert-banner-icon i.fa-circle-info")
  end

  it "omits the icon when icon is false" do
    render_inline(described_class.new(body: "Plain", type: :danger, icon: false))

    expect(page).to have_no_css(".alert-banner-icon")
    expect(page).to have_css(".alert.theme-danger > .alert-banner-content .alert-banner-text", text: "Plain")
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

    expect(page).to have_css("div#export-alert.alert.theme-info.mb-3")
  end

  it "renders only the alert's icon and content without the wrapper" do
    render_inline(described_class.new(header: "Flash", wrapper: false))

    expect(page).to have_no_css(".alert")
    expect(page).to have_css(".alert-banner-icon + .alert-banner-content .alert-heading", text: "Flash")
  end

  it "omits the heading when there is no header" do
    render_inline(described_class.new(header: nil, body: "Body only"))

    expect(page).to have_no_css(".alert-heading")
    expect(page).to have_css(".alert .alert-banner-text", text: "Body only")
  end

  it "maps Bootstrap 5 light and dark alerts to Bootstrap 6 themes" do
    render_inline(described_class.new(header: "Old", type: :dark))

    expect(page).to have_css(".alert.theme-inverse")
  end

  it "rejects unknown types" do
    expect { described_class.new(header: "X", type: :purple) }.to raise_error(ArgumentError, /type must be one of/)
  end

  it "builds from an alert DSL model" do
    alert = Catalyst::Models::Alert.new(header: "Heads up", body: "Body", type: :warning, html_attrs: {class: "mt-2"})
    render_inline(described_class.from_model(alert))

    expect(page).to have_css(".alert.theme-warning.mt-2 i.fa-triangle-exclamation")
  end
end

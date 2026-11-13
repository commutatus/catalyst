require "rails_helper"

RSpec.describe CmAdmin::UI::Chart::Component do
  let(:option) { {series: [{type: "line", data: [1, 2]}]} }

  it "hands the option to the chart controller as JSON" do
    render_inline(described_class.new(option:))

    chart = page.find(".cm-chart__canvas[data-controller='chart']")
    expect(JSON.parse(chart["data-chart-option-value"])).to eq("series" => [{"type" => "line", "data" => [1, 2]}])
  end

  it "sizes the chart, defaulting to full width and 450px" do
    render_inline(described_class.new(option:))
    expect(page.find(".cm-chart__canvas")["style"]).to eq("width: 100%; height: 450px")

    render_inline(described_class.new(option:, height: "200px", width: "50%"))
    expect(page.find(".cm-chart__canvas")["style"]).to eq("width: 50%; height: 200px")
  end

  it "uses the CmAdmin theme unless another is named" do
    render_inline(described_class.new(option:))
    chart = page.find(".cm-chart__canvas[data-chart-theme-value='cm_admin']")
    expect(JSON.parse(chart["data-chart-theme-definition-value"])["color"].first).to eq("#6554e0")

    render_inline(described_class.new(option:, theme: :vintage))
    chart = page.find(".cm-chart__canvas[data-chart-theme-value='vintage']")
    expect(JSON.parse(chart["data-chart-theme-definition-value"])).to include("backgroundColor" => "#fef8ef")
  end

  it "sends no theme when the theme is false" do
    render_inline(described_class.new(option:, theme: false))

    expect(page).to have_no_css("[data-chart-theme-value]")
    expect(page).to have_no_css("[data-chart-theme-definition-value]")
  end

  it "sends the unit for tooltips only when one is given" do
    render_inline(described_class.new(option:, unit: "%"))
    expect(page).to have_css(".cm-chart__canvas[data-chart-unit-value='%']")

    render_inline(described_class.new(option:))
    expect(page).to have_no_css("[data-chart-unit-value]")
  end

  it "rejects a theme that has no file" do
    expect { described_class.new(option:, theme: "brnad") }.to raise_error(ArgumentError, /Unknown chart theme "brnad"/)
  end

  it "renders no script tag" do
    render_inline(described_class.new(option:))

    expect(page).to have_no_css("script", visible: :all)
  end
end

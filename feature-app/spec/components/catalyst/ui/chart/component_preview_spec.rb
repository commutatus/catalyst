require "rails_helper"

RSpec.describe Catalyst::UI::Chart::ComponentPreview do
  def render_example(name, **params)
    render_preview(name, from: described_class, params:)
  end

  described_class.examples.each do |example|
    it "renders the #{example} preview" do
      render_example(example)

      expect(page).to have_css("[data-controller='chart']")
    end
  end

  describe "playground" do
    def option
      JSON.parse(page.find("[data-controller='chart']")["data-chart-option-value"])
    end

    it "turns each parameter into the matching chart option" do
      render_example(:playground, type: "stacked_bar", data: "grouped_hash", unit: "h", decimals: "1", x_label: "Month",
        y_label: "Hours", legend: "top", colors: "Paid=#111111", highlight: "none")

      expect(option["series"].pluck("name")).to eq(%w[Paid Free])
      expect(option["series"].first["itemStyle"]).to include("color" => "#111111")
      expect(option["xAxis"]).to include("name" => "Month")
      expect(option["yAxis"]).to include("name" => "Hours")
      expect(option["legend"]).to eq("top" => 0)
      expect(page).to have_css("[data-chart-unit-value='h'][data-chart-theme-value='cm_admin']")
    end

    it "reads grades and gauge values" do
      render_example(:playground, type: "grade_gauge", value: 82, grades: "Poor:50, Fair:70, Good:90")

      expect(option["series"].first["data"]).to eq([{"value" => 82, "name" => "Score: Good"}])
    end

    it "merges raw ECharts options over the result" do
      render_example(:playground, raw_options: '{"title": {"text": "Signups"}}')

      expect(option["title"]).to eq("text" => "Signups")
    end

    it "turns the animation off, or tunes it, from the animation parameters" do
      render_example(:playground, animation: "off")
      expect(option).to include("animation" => false)

      render_example(:playground, animation: "on", animation_duration: 800, animation_easing: "elasticOut")
      expect(option).to include("animationDuration" => 800, "animationEasing" => "elasticOut")

      render_example(:playground)
      expect(option).not_to include("animation", "animationDuration", "animationEasing")
    end

    it "draws without a theme when the theme is none" do
      render_example(:playground, theme: "none")

      expect(page).to have_no_css("[data-chart-theme-value]")
    end

    it "says what is wrong with options that are not JSON" do
      render_example(:playground, raw_options: "{nope")

      expect(page).to have_css(".alert.theme-danger", text: /unexpected token|expected object key/)
    end
  end
end

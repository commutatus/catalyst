require "rails_helper"

RSpec.describe Catalyst::Charts::OptionBuilder do
  def build(type, data, **)
    described_class.new(type:, data:, **).build
  end

  describe ".supported?" do
    it "accepts both the short and the legacy *_chart names" do
      expect(described_class.supported?(:pie)).to be(true)
      expect(described_class.supported?(:stacked_bar_chart)).to be(true)
      expect(described_class.supported?(:sankey)).to be(false)
    end
  end

  it "rejects unsupported types" do
    expect { build(:sankey, {}) }.to raise_error(ArgumentError, /Unsupported chart type/)
  end

  describe "theme" do
    it "takes the palette from the theme, so labels contrast fills without an explicit one" do
      expect(build(:bar, {"Jan" => 3})[:series].first[:label]).to include(color: "#ffffff")

      slice = build(:pie, {"Jan" => 3, "Feb" => 4}, label: {position: "inside"})[:series].first[:data].first
      expect(slice[:label]).to include(color: "#ffffff")
    end

    it "uses no palette for theme: false" do
      expect(build(:bar, {"Jan" => 3}, theme: false)[:series].first[:label]).to eq(show: true)
      expect(build(:area, {"Jan" => 3}, theme: false)[:series].first[:areaStyle]).to eq({})
    end

    it "lets an explicit palette win" do
      expect(build(:bar, {"Jan" => 3}, theme: false, palette: %w[#6554e0])[:series].first[:label]).to include(color: "#ffffff")
    end
  end

  describe "line and bar charts" do
    it "maps a hash to categories and one series" do
      option = build(:line, {"Jan" => 3, "Feb" => 5})

      expect(option[:xAxis]).to eq(type: "category", data: %w[Jan Feb])
      expect(option[:yAxis]).to eq(type: "value")
      expect(option[:series]).to eq([{type: "line", data: [3, 5]}])
    end

    it "accepts an array of pairs" do
      expect(build(:line_chart, [["Jan", 3], ["Feb", 5]])[:series]).to eq([{type: "line", data: [3, 5]}])
    end

    it "aligns named series to the union of their categories" do
      option = build(:line, [
        {name: "Paid", data: {"Jan" => 1, "Mar" => 3}},
        {name: "Free", data: {"Feb" => 2, "Mar" => 4}}
      ])

      expect(option[:xAxis][:data]).to eq(%w[Jan Mar Feb])
      expect(option[:series]).to eq([
        {type: "line", data: [1, 3, nil], name: "Paid"},
        {type: "line", data: [nil, 4, 2], name: "Free"}
      ])
    end

    it "swaps the axes when vertical" do
      option = build(:bar, {"Jan" => 3}, vertical: true)

      expect(option[:xAxis]).to eq(type: "value")
      expect(option[:yAxis]).to eq(type: "category", data: ["Jan"])
    end

    it "labels bars and puts the legend at the bottom" do
      option = build(:bar, {"Jan" => 3})

      expect(option[:legend]).to eq(bottom: "0")
      expect(option[:series].first[:label]).to eq(show: true, color: "#ffffff")
      expect(option[:tooltip]).to eq(trigger: "axis", axisPointer: {type: "shadow"})
    end

    it "hides labels when label is false" do
      expect(build(:bar, {"Jan" => 3}, label: false)[:series].first[:label]).to eq(show: false)
      expect(build(:pie, {"Jan" => 3}, label: false)[:series].first[:label]).to include(show: false)
    end

    it "draws inside labels in a colour that contrasts the bar" do
      dark = build(:bar, {"Jan" => 3}, palette: %w[#6554e0 #ffc845])[:series].first
      light = build(:bar, {"Jan" => 3}, palette: %w[#ffc845 #6554e0])[:series].first

      expect(dark[:label]).to include(color: "#ffffff")
      expect(light[:label]).not_to include(:color)
    end

    it "contrasts each series' labels and each coloured point with its own fill" do
      option = build(:bar, {"Jan" => 0, "Feb" => 4}, palette: %w[#6554e0], colors: {"Feb" => "#ffc845"})
      data = option[:series].first[:data]

      expect(data.first).to eq(value: 0, label: {color: "#212529"})
      expect(data.last).to eq({value: 4, itemStyle: {color: "#ffc845"}, label: {color: "#212529"}})

      stacked = build(:stacked_bar, [{name: "A", data: {"Jan" => 1}}, {name: "B", data: {"Jan" => 2}}],
        palette: %w[#6554e0 #ffc845])[:series]
      expect(stacked.pluck(:label).map { |l| l[:color] }).to eq(["#ffffff", nil])
    end

    it "contrasts labels drawn inside pie slices, and leaves outside labels in ink" do
      data = {"Jan" => 3, "Feb" => 4}
      slices = build(:pie, data, label: {position: "inside"}, palette: %w[#6554e0 #ffc845])[:series].first[:data]
      expect(slices.map { |slice| slice[:label] }).to eq([{show: true, color: "#ffffff"}, {show: true}])

      outside = build(:pie, data, palette: %w[#6554e0 #ffc845])[:series].first[:data]
      expect(outside.map { |slice| slice[:label] }).to eq([{show: true}, {show: true}])
    end

    it "labels inside pie slices with the value only, and outside slices in full" do
      inside = build(:pie, {"Jan" => 3}, label: {position: "inside"})[:series].first[:label]
      outside = build(:pie, {"Jan" => 3})[:series].first[:label]
      expect(inside[:formatter]).to eq("{c}")
      expect(outside[:formatter]).to eq("{b}: {c} ({d}%)")
    end

    it "keeps a label formatter the caller supplied" do
      label = build(:pie, {"Jan" => 3}, label: {formatter: "{b}"})[:series].first[:label]
      expect(label[:formatter]).to eq("{b}")
    end

    it "treats a label position set in options.series.label like the label argument" do
      slices = build(:pie, {"Jan" => 3}, options: {series: {label: {position: "inside"}}},
        palette: %w[#6554e0])[:series].first[:data]
      expect(slices.first[:label]).to include(color: "#ffffff")
      expect(build(:pie, {"Jan" => 3}, options: {series: {label: {position: "inside"}}})[:series].first[:label][:formatter]).to eq("{c}")

      series = build(:bar, {"Jan" => 3}, options: {series: {label: {position: "top"}}}, palette: %w[#6554e0])[:series].first
      expect(series[:label]).not_to include(:color)
    end

    it "keeps the ink colour when the label position is outside the mark" do
      series = build(:bar, {"Jan" => 3}, label: {position: "top"}, palette: %w[#6554e0])[:series].first
      expect(series[:label]).not_to include(:color)
      expect(series[:data]).to eq([3])
    end

    it "reads shorthand hex and rgb() fills" do
      data = build(:bar, {"Jan" => 1, "Feb" => 2}, colors: {"Jan" => "#6040e0", "Feb" => "rgb(255, 200, 69)"})
        .dig(:series, 0, :data)
      expect(data).to eq([
        {value: 1, itemStyle: {color: "#6040e0"}},
        {value: 2, itemStyle: {color: "rgb(255, 200, 69)"}, label: {color: "#212529"}}
      ])
    end

    it "stacks every series of a stacked bar" do
      option = build(:stacked_bar, [{name: "Paid", data: {"Jan" => 1}}, {name: "Free", data: {"Jan" => 2}}])

      expect(option[:series].pluck(:stack)).to eq(%w[stack stack])
      expect(option[:series].pluck(:type)).to eq(%w[bar bar])
      expect(option[:series].pluck(:itemStyle)).to all(eq(borderRadius: 0))
    end
  end

  describe "zero values" do
    let(:data) { [{name: "Paid", data: {"Jan" => 0, "Feb" => 4}}, {name: "Free", data: {"Jan" => 2, "Feb" => 0}}] }

    it "hides the label of a zero segment in a stacked bar but keeps its value" do
      series = build(:stacked_bar, data)[:series]

      expect(series.first[:data]).to eq([{value: 0, label: {show: false}}, 4])
      expect(series.last[:data]).to eq([2, {value: 0, label: {show: false}}])
    end

    it "does the same for stacked horizontal bars" do
      expect(build(:stacked_horizontal_bar, data)[:series].first[:data].first).to eq(value: 0, label: {show: false})
    end

    it "leaves zeros alone in stacked areas and keeps a plain bar's zero label in ink" do
      expect(build(:bar, {"Jan" => 0})[:series].first[:data]).to eq([{value: 0, label: {color: "#212529"}}])
      expect(build(:stacked_area, data)[:series].first[:data]).to eq([0, 4])
    end

    it "hides the label of a coloured zero segment in a single-series stack" do
      series = build(:stacked_bar, {"Jan" => 0, "Feb" => 4}, colors: {"Jan" => "#333333"})[:series].first

      expect(series[:data].first).to include(value: 0, label: {show: false})
      expect(series[:data].last).to eq(4)
    end
  end

  describe "area charts" do
    def fade(rgb)
      {color: {type: "linear", x: 0, y: 0, x2: 0, y2: 1, colorStops: [{offset: 0, color: "rgba(#{rgb}, 0.35)"}, {offset: 1, color: "rgba(#{rgb}, 0)"}]}}
    end

    it "fills the area under a line with the theme colour" do
      expect(build(:area, {"Jan" => 3})[:series]).to eq([{type: "line", data: [3], areaStyle: fade("101, 84, 224")}])
    end

    it "stacks the series of a stacked area and shows a legend" do
      option = build(:stacked_area, [{name: "Paid", data: {"Jan" => 1}}, {name: "Free", data: {"Jan" => 0}}])

      expect(option[:series]).to eq([
        {type: "line", data: [1], name: "Paid", areaStyle: fade("101, 84, 224"), stack: "stack"},
        {type: "line", data: [0], name: "Free", areaStyle: fade("48, 195, 158"), stack: "stack"}
      ])
      expect(option[:legend]).to eq(bottom: "0")
    end
  end

  describe "stacked horizontal bar charts" do
    it "stacks bars with the categories on the y axis" do
      option = build(:stacked_horizontal_bar, [{name: "Paid", data: {"Jan" => 1}}, {name: "Free", data: {"Jan" => 2}}])

      expect(option[:xAxis]).to eq(type: "value")
      expect(option[:yAxis]).to eq(type: "category", data: ["Jan"])
      expect(option[:series].pluck(:type, :stack)).to eq([%w[bar stack], %w[bar stack]])
    end
  end

  describe "grade gauges" do
    def gauge(data, **)
      build(:grade_gauge, data, **)[:series].first
    end

    it "splits 0 to 100 into four equal grades by default" do
      series = gauge(72)

      expect(series).to include(type: "gauge", min: 0, max: 100)
      expect(series[:axisLine][:lineStyle][:color].map(&:first)).to eq([0.25, 0.5, 0.75, 1.0])
      expect(series[:data]).to eq([{value: 72, name: "B"}])
    end

    it "names the value when given a hash" do
      expect(gauge({"Score" => 20})[:data]).to eq([{value: 20, name: "Score: D"}])
    end

    it "uses custom grades and range" do
      series = gauge(4.2, min: 1, max: 5, grades: {"Good" => 5, "Poor" => 3})

      expect(series[:axisLine][:lineStyle][:color].map(&:first)).to eq([0.5, 1.0])
      expect(series[:data].first[:name]).to eq("Good")
    end

    it "gives a value above the range the top grade" do
      expect(gauge(140)[:data].first[:name]).to eq("A")
    end

    it "names no grade for a nil value" do
      expect(gauge({"Profile" => nil})[:data]).to eq([{value: nil, name: "Profile"}])
    end

    it "has no axes" do
      expect(build(:grade_gauge, 72)).not_to include(:xAxis, :yAxis)
    end
  end

  describe "horizontal bar charts" do
    it "puts the categories on the y axis" do
      option = build(:horizontal_bar, {"Jan" => 3})

      expect(option[:yAxis]).to eq(type: "category", data: ["Jan"])
      expect(option[:series]).to eq([{type: "bar", data: [3], label: {show: true, color: "#ffffff"}}])
    end
  end

  describe "donut charts" do
    it "is a pie with a hole" do
      series = build(:donut, {"Admin" => 2})[:series].first

      expect(series).to include(type: "pie", radius: %w[40% 70%])
    end
  end

  describe "gauges" do
    it "shows a named value in a range" do
      series = build(:gauge, {"Load" => 40}, max: 200)[:series].first

      expect(series).to eq(type: "gauge", min: 0, max: 200, detail: {formatter: "{value}", valueAnimation: true}, data: [{value: 40, name: "Load"}])
    end
  end

  describe "custom charts" do
    it "uses the data as the ECharts option and merges options over it" do
      option = build(:custom, {"series" => [{"type" => "treemap", "data" => []}]}, options: {title: {text: "Usage"}})

      expect(option).to eq(series: [{type: "treemap", data: []}], title: {text: "Usage"})
    end
  end

  describe "pie charts" do
    it "builds named slices with a percentage label and no axes" do
      option = build(:pie, {"Admin" => 2, "Staff" => 6})
      series = option[:series].first

      expect(option).not_to include(:xAxis, :yAxis)
      expect(series[:data].pluck(:name, :value)).to eq([["Admin", 2], ["Staff", 6]])
      expect(series[:label]).to eq(show: true, formatter: "{b}: {c} ({d}%)")
      expect(option[:legend]).to eq(orient: "vertical", right: true)
    end

    it "hides the label of empty slices" do
      slices = build(:pie, {"Admin" => 0, "Staff" => 6})[:series].first[:data]

      expect(slices.first).to include(label: {show: false}, labelLine: {show: false})
      expect(slices.last).to include(label: {show: true})
    end

    it "builds slices from name and value hashes, with the same number, colour and label handling" do
      slices = build(:pie, [{name: "Paid", value: BigDecimal("3.456")}, {name: "Free", value: 0}],
        decimals: 1, colors: {"Paid" => "#333333"})[:series].first[:data]

      expect(slices.first).to include(name: "Paid", value: 3.5, itemStyle: {color: "#333333"})
      expect(slices.last).to include(name: "Free", label: {show: false})
      expect(slices.to_json).to include("3.5")
    end

    it "rejects grouped series with a clear error" do
      data = {["Paid", "Jan"] => 1, ["Free", "Jan"] => 2}

      expect { build(:pie, data) }.to raise_error(ArgumentError, /one value per slice/)
    end
  end

  describe "highlight" do
    it "keeps the largest bar in colour with its value on top and mutes the rest" do
      option = build(:bar, {"Mon" => 3, "Tue" => 8, "Wed" => 5}, highlight: :max)

      expect(option[:series].first[:data]).to eq([
        {value: 3, itemStyle: {color: "#e9ecef"}, label: {show: false}},
        {value: 8, label: {show: true, position: "top", fontWeight: 600, color: "#212529"}},
        {value: 5, itemStyle: {color: "#e9ecef"}, label: {show: false}}
      ])
      expect(option[:legend]).to eq(show: false)
    end

    it "accepts :min or a category name" do
      data = {"Mon" => 3, "Tue" => 8}

      expect(build(:bar, data, highlight: :min)[:series].first[:data].first).to include(label: include(show: true))
      expect(build(:bar, data, highlight: "Tue")[:series].first[:data].last).to include(label: include(show: true))
    end

    it "is ignored when there are several series" do
      series = build(:bar, [{name: "A", data: {"Mon" => 1}}, {name: "B", data: {"Mon" => 2}}], highlight: :max)[:series]

      expect(series.pluck(:data)).to eq([[1], [2]])
    end

    it "matches a raw key against its label" do
      data = {"in_progress" => 3, "done" => 5}

      expect(build(:bar, data, highlight: "in_progress")[:series].first[:data].first).to include(label: include(show: true))
      expect(build(:bar, {5 => 3, 7 => 1}, highlight: 5)[:series].first[:data].first).to include(label: include(show: true))
    end

    it "leaves every bar in colour when the category is not found" do
      expect(build(:bar, {"Mon" => 3, "Tue" => 8}, highlight: "Fri")[:series].first[:data]).to eq([3, 8])
    end
  end

  describe "animation" do
    let(:data) { {"Jan" => 3} }

    it "keeps ECharts' own animation unless told otherwise" do
      expect(build(:bar, data)).not_to include(:animation, :animationDuration, :animationEasing)
      expect(build(:bar, data, animation: true)).not_to include(:animation)
    end

    it "turns the animation off with false" do
      expect(build(:bar, data, animation: false)).to include(animation: false)
    end

    it "tunes the duration and the easing" do
      option = build(:bar, data, animation: {duration: 1500, easing: :cubic_out})

      expect(option).to include(animationDuration: 1500, animationEasing: "cubicOut")
      expect(option).not_to include(:animation)
    end

    it "takes either setting alone and an easing already in ECharts' spelling" do
      expect(build(:bar, data, animation: {duration: 0})).to include(animationDuration: 0)
      expect(build(:bar, data, animation: {easing: "elasticOut"})).to include(animationEasing: "elasticOut")
    end

    it "works for every kind of chart" do
      expect(build(:donut, data, animation: false)).to include(animation: false)
      expect(build(:progress_gauge, 40, animation: false)).to include(animation: false)
      expect(build(:custom, {series: []}, animation: false)).to include(animation: false)
    end

    it "lets a raw ECharts option have the last word" do
      option = build(:bar, data, animation: false, options: {animation: true, animationDuration: 300})

      expect(option).to include(animation: true, animationDuration: 300)
    end

    it "rejects settings it does not know" do
      expect { build(:bar, data, animation: :slow) }.to raise_error(ArgumentError, /animation must be true, false or a hash/)
      expect { build(:bar, data, animation: {delay: 10}) }.to raise_error(ArgumentError, /animation takes :duration and :easing, got :delay/)
      expect { build(:bar, data, animation: {duration: -1}) }.to raise_error(ArgumentError, /duration must be a number of milliseconds/)
      expect { build(:bar, data, animation: {duration: "fast"}) }.to raise_error(ArgumentError, /duration must be a number of milliseconds/)
    end
  end

  describe "gradient areas" do
    it "fades the area from the theme colour of each series" do
      series = build(:stacked_area, [{name: "A", data: {"Jan" => 1}}, {name: "B", data: {"Jan" => 2}}], palette: %w[#6554e0 #30c39e])[:series]

      expect(series.first[:areaStyle][:color][:colorStops]).to eq([
        {offset: 0, color: "rgba(101, 84, 224, 0.35)"},
        {offset: 1, color: "rgba(101, 84, 224, 0)"}
      ])
      expect(series.last[:areaStyle][:color][:colorStops].first[:color]).to eq("rgba(48, 195, 158, 0.35)")
    end

    it "fades from a named colour even without a palette" do
      series = build(:area, [{name: "A", data: {"Jan" => 1}}], colors: {"A" => "#111111"})[:series].first

      expect(series[:areaStyle][:color][:colorStops].first[:color]).to eq("rgba(17, 17, 17, 0.35)")
    end

    it "leaves the area plain without a theme" do
      expect(build(:area, {"Jan" => 3}, theme: false)[:series].first[:areaStyle]).to eq({})
    end
  end

  describe "progress gauges" do
    it "fills a ring up to the value, as the gauge's own progress arc so that it animates" do
      series = build(:progress_gauge, {"On track" => 68}, unit: "%")[:series].first

      expect(series[:progress]).to include(show: true, itemStyle: {color: "#30c39e"})
      expect(series[:axisLine][:lineStyle][:color]).to eq([[1, "#e9ecef"]])
      expect(series[:detail]).to include(formatter: "{value}%", valueAnimation: true)
      expect(series[:pointer]).to eq(show: false)
      expect(series[:data]).to eq([{value: 68, name: "On track"}])
    end

    it "fills in the colour given for the gauge's name" do
      series = build(:progress_gauge, {"On track" => 68}, colors: {"On track" => "#6554e0"})[:series].first

      expect(series[:progress][:itemStyle]).to eq(color: "#6554e0")
    end
  end

  describe "axis labels" do
    it "names the horizontal and vertical axes" do
      option = build(:bar, {"Jan" => 3}, x_label: "Month", y_label: "Signups")

      expect(option[:xAxis]).to include(type: "category", name: "Month", nameLocation: "middle")
      expect(option[:yAxis]).to include(type: "value", name: "Signups", nameLocation: "middle")
    end

    it "keeps x on the horizontal axis when the bars are horizontal" do
      option = build(:horizontal_bar, {"Open" => 3}, x_label: "Count", y_label: "Status")

      expect(option[:xAxis]).to include(type: "value", name: "Count")
      expect(option[:yAxis]).to include(type: "category", name: "Status")
    end

    it "adds no axis name when none is given" do
      expect(build(:bar, {"Jan" => 3})[:xAxis]).not_to include(:name)
    end
  end

  describe "unit and decimals" do
    it "appends the unit to bar labels and the value axis" do
      option = build(:bar, {"Jan" => 3}, unit: "%")

      expect(option[:series].first[:label]).to eq(show: true, formatter: "{c}%", color: "#ffffff")
      expect(option[:yAxis][:axisLabel]).to eq(formatter: "{value}%")
    end

    it "appends the unit to pie and gauge values" do
      expect(build(:pie, {"A" => 1}, unit: "h")[:series].first[:label][:formatter]).to eq("{b}: {c}h ({d}%)")
      expect(build(:gauge, 40, unit: "%")[:series].first[:detail][:formatter]).to eq("{value}%")
    end

    it "rounds values and sends decimals as numbers" do
      option = build(:bar, {"Jan" => BigDecimal("3.456"), "Feb" => 2}, decimals: 1)

      expect(option[:series].first[:data]).to eq([3.5, 2])
      expect(option.to_json).to include("[3.5,2]")
    end
  end

  describe "colors" do
    it "colours a single series per category" do
      series = build(:bar, {"Open" => 3, "Done" => 5}, colors: {"Done" => "#3ba272"})[:series].first

      expect(series[:data]).to eq([3, {value: 5, itemStyle: {color: "#3ba272"}, label: {color: "#212529"}}])
    end

    it "colours each named series" do
      series = build(:stacked_bar, [{name: "Paid", data: {"Jan" => 1}}, {name: "Free", data: {"Jan" => 2}}], colors: {Paid: "#111111"})[:series]

      expect(series.first[:itemStyle]).to include(color: "#111111")
      expect(series.last[:itemStyle]).not_to include(:color)
    end

    it "colours the line as well as the points of a line series" do
      series = build(:line, [{name: "Paid", data: {"Jan" => 1}}], colors: {"Paid" => "#111111"})[:series].first

      expect(series).to include(itemStyle: {color: "#111111"}, lineStyle: {color: "#111111"})
    end

    it "colours pie slices by name" do
      slice = build(:pie, {"Admin" => 2}, colors: {"Admin" => "#333333"})[:series].first[:data].first

      expect(slice[:itemStyle]).to eq(color: "#333333")
    end

    it "matches keys by their label, the way the data shows them" do
      series = build(:bar, {"in_progress" => 3, "done" => 5}, colors: {in_progress: "#3ba272"})[:series].first

      expect(series[:data]).to eq([{value: 3, itemStyle: {color: "#3ba272"}, label: {color: "#212529"}}, 5])
    end
  end

  describe "options" do
    it "deep merges raw ECharts options last" do
      option = build(:line, {"Jan" => 3}, options: {tooltip: {trigger: "item"}, title: {text: "Signups"}})

      expect(option[:tooltip]).to eq(trigger: "item")
      expect(option[:title]).to eq(text: "Signups")
    end

    it "applies a series hash to every series" do
      option = build(:line, [{name: "A", data: {"Jan" => 1}}, {name: "B", data: {"Jan" => 2}}], options: {series: {smooth: true}})

      expect(option[:series].pluck(:smooth)).to eq([true, true])
    end

    it "replaces the default legend instead of merging into it" do
      expect(build(:bar, {"Jan" => 3}, options: {legend: {top: 0}})[:legend]).to eq(top: 0)
    end

    it "rejects JavaScript in options, naming where it is" do
      options = {series: {label: {formatter: -> {}}}}

      expect { build(:bar, {"Jan" => 3}, options:) }
        .to raise_error(ArgumentError, /series\.label\.formatter is JavaScript.*unit:/)
    end

    it "produces JSON without JavaScript functions" do
      json = build(:stacked_bar, [{name: "A", data: {"Jan" => 0}}]).to_json

      expect(json).not_to include("function")
    end
  end
end

module CmAdmin
  module UI
    module Chart
      class ComponentPreview < ViewComponent::Preview
        MONTHLY = {"Jan" => 12, "Feb" => 19, "Mar" => 7, "Apr" => 0}.freeze
        BY_PLAN = [
          {name: "Paid", data: {"Jan" => 8, "Feb" => 11, "Mar" => 0, "Apr" => 4}},
          {name: "Free", data: {"Jan" => 4, "Feb" => 8, "Mar" => 7, "Apr" => 0}}
        ].freeze

        DATASETS = {
          "single_series" => MONTHLY,
          "multi_series" => BY_PLAN,
          "grouped_hash" => {["Paid", "Jan"] => 8, ["Free", "Jan"] => 4, ["Paid", "Feb"] => 11, ["Free", "Feb"] => 8,
                             ["Paid", "Mar"] => 0, ["Free", "Mar"] => 7},
          "decimals" => {"Jan" => 12.3456, "Feb" => 19.5, "Mar" => 7.25, "Apr" => 0},
          "dates" => {Date.new(2026, 1, 1) => 12, Date.new(2026, 2, 1) => 19, Date.new(2026, 3, 1) => 7, Date.new(2026, 4, 1) => 4},
          "many_categories" => (1..24).to_h { |week| ["W#{week}", (Math.sin(week / 3.0) * 8 + 10).round] },
          "enum_labels" => {"in_progress" => 5, "on_hold" => 2, nil => 3, :completed => 9}
        }.freeze
        GAUGES = %w[gauge grade_gauge progress_gauge].freeze

        # Every option a chart takes, so any combination can be tried. The data method is replaced by the
        # `data` presets; `raw_options` is merged over the result like `chart_attrs: {options: {...}}`.
        #
        # @param type select { choices: [line, area, stacked_area, bar, horizontal_bar, stacked_bar, stacked_horizontal_bar, pie, donut, gauge, grade_gauge, progress_gauge, custom] }
        # @param data select { choices: [auto, single_series, multi_series, grouped_hash, decimals, dates, many_categories, enum_labels] }
        # @param value number "Gauges: the value shown"
        # @param min number "Gauges: start of the range"
        # @param max number "Gauges: end of the range"
        # @param grades text "Grade gauge: grade:highest value, e.g. D:40, C:60, B:80, A:100"
        # @param x_label text
        # @param y_label text
        # @param unit text "Appended to labels, the value axis and tooltips, e.g. %"
        # @param decimals number "Rounds every value"
        # @param date_format text "For date keys, e.g. %b %Y"
        # @param vertical toggle "Categories on the y axis"
        # @param show_labels toggle "Value labels on bars, slices and stages"
        # @param highlight select { choices: [none, max, min, Feb] }
        # @param colors text "Name=colour pairs, e.g. Jan=#fd7e14, Paid=#30c39e"
        # @param legend select { choices: [default, hidden, top, bottom, right] }
        # @param raw_options textarea "ECharts options as JSON, merged over the result"
        # @param theme select { choices: [cm_admin, vintage, none] }
        # @param animation select { choices: [on, off] }
        # @param animation_duration number "Milliseconds; ECharts' default when empty"
        # @param animation_easing select { choices: [default, linear, cubicOut, elasticOut, bounceOut] }
        # @param height text
        # @param width text
        def playground(type: "bar", data: "auto", value: 68, min: 0, max: 100, grades: "", x_label: "", y_label: "", unit: "",
          decimals: nil, date_format: "", vertical: false, show_labels: true, highlight: "none", colors: "", legend: "default",
          raw_options: "", theme: "cm_admin", animation: "on", animation_duration: nil, animation_easing: "default",
          height: "450px", width: "100%")
          theme = (theme.to_s == "none") ? false : theme.to_s
          option = CmAdmin::Charts::OptionBuilder.new(
            type: type.to_s,
            data: dataset_for(type.to_s, data.to_s, value),
            vertical:, label: show_labels ? nil : {show: false}, min: min.presence&.to_f || 0, max: max.presence&.to_f || 100,
            grades: parse_pairs(grades) { |number| number.to_f }.presence, x_label: x_label.presence, y_label: y_label.presence,
            unit: unit.presence, decimals: decimals.presence&.to_i, colors: parse_pairs(colors) { |colour| colour },
            date_format: date_format.presence, highlight: highlight_for(highlight),
            animation: animation_for(animation, animation_duration, animation_easing),
            palette: theme ? CmAdmin::Charts::Theme.find(theme)&.dig("color") : nil,
            options: legend_options(legend).deep_merge(parse_json(raw_options))
          ).build
          render Component.new(option:, theme:, unit: unit.presence, height:, width:)
        rescue ArgumentError, JSON::ParserError => e
          render CmAdmin::UI::Alert::Component.new(header: ERB::Util.html_escape(e.message), type: :danger)
        end

        # @param theme select { choices: [cm_admin, vintage] }
        # @param type select { choices: [stacked_bar, stacked_area, pie, donut, line] }
        def themed(theme: :cm_admin, type: :stacked_bar)
          data = %w[stacked_bar stacked_area].include?(type.to_s) ? BY_PLAN : MONTHLY
          render Component.new(option: option_for(type, data), theme:)
        end

        # Axis names, a unit on every value and a colour per category, with no JavaScript.
        def labelled_and_coloured
          data = {"In Progress" => 41.26, "Escalated" => 7.5, "Completed" => 82}
          colors = {"In Progress" => "#fac858", "Escalated" => "#ee6666", "Completed" => "#3ba272"}
          option = option_for(:horizontal_bar, data, x_label: "Share of requests", y_label: "Status", unit: "%", decimals: 1, colors:)
          render Component.new(option:, unit: "%", height: "320px")
        end

        # One bar in colour, the rest muted.
        def highlighted_bar
          week = {"Sun" => 4200, "Mon" => 5100, "Tue" => 8162, "Wed" => 4800, "Thu" => 3900, "Fri" => 5600, "Sat" => 6100}
          render Component.new(option: option_for(:bar, week, highlight: :max), height: "280px")
        end

        # @param value number
        def progress_gauge(value: 68)
          render Component.new(option: option_for(:progress_gauge, {"On track for 80% target" => value.to_f}, unit: "%"), height: "280px")
        end

        def gradient_area
          palette = CmAdmin::Charts::Theme.find(:cm_admin)["color"]
          render Component.new(option: option_for(:area, MONTHLY, palette:), height: "280px")
        end

        def horizontal_bar
          render Component.new(option: option_for(:horizontal_bar, MONTHLY))
        end

        def donut
          render Component.new(option: option_for(:donut, MONTHLY))
        end

        # @param value number
        def gauge(value: 40)
          render Component.new(option: option_for(:gauge, {"Load" => value.to_f}), height: "320px")
        end

        # The data is a complete ECharts option, for chart types CmAdmin has no builder for.
        def custom
          treemap = {series: [{type: "treemap", data: [{name: "Paid", value: 23}, {name: "Free", value: 19}]}]}
          render Component.new(option: option_for(:custom, treemap))
        end

        def area
          render Component.new(option: option_for(:area, MONTHLY))
        end

        def stacked_area
          render Component.new(option: option_for(:stacked_area, BY_PLAN))
        end

        def stacked_horizontal_bar
          render Component.new(option: option_for(:stacked_horizontal_bar, BY_PLAN))
        end

        # @param score number
        def grade_gauge(score: 72)
          render Component.new(option: option_for(:grade_gauge, {"Score" => score.to_f}), height: "320px")
        end

        def grade_gauge_with_custom_grades
          grades = {"Poor" => 50, "Fair" => 70, "Good" => 90, "Excellent" => 100}
          render Component.new(option: option_for(:grade_gauge, 84, grades:), height: "320px")
        end

        def pie
          render Component.new(option: option_for(:pie, MONTHLY))
        end

        def stacked_bar
          render Component.new(option: option_for(:stacked_bar, BY_PLAN))
        end

        def multi_series_line
          render Component.new(option: option_for(:line, BY_PLAN, options: {legend: {top: 0}}))
        end

        private

        def option_for(type, data, **)
          CmAdmin::Charts::OptionBuilder.new(type:, data:, **).build
        end

        def dataset_for(type, data, value)
          if GAUGES.include?(type)
            {"Score" => value.to_f}
          elsif type == "custom"
            {series: [{type: "treemap", data: [{name: "Paid", value: 23}, {name: "Free", value: 19}]}]}
          elsif data == "auto"
            type.start_with?("stacked") ? BY_PLAN : MONTHLY
          else
            DATASETS.fetch(data)
          end
        end

        # "Jan=#fd7e14, Paid=#30c39e" => {"Jan" => "#fd7e14", "Paid" => "#30c39e"}; the block converts each value.
        def parse_pairs(text)
          text.to_s.split(",").filter_map { |pair| pair.split(/[=:]/, 2).map(&:strip) if pair.match?(/[=:]/) }
            .to_h { |name, value| [name, yield(value)] }
        end

        def parse_json(text)
          text.to_s.strip.empty? ? {} : JSON.parse(text, symbolize_names: true)
        end

        def animation_for(animation, duration, easing)
          return false if animation.to_s == "off"

          {duration: duration.presence&.to_i, easing: (easing.to_s unless easing.to_s == "default")}.compact.presence
        end

        def highlight_for(highlight)
          case highlight.to_s
          when "none", "" then nil
          when "max", "min" then highlight.to_sym
          else highlight.to_s
          end
        end

        def legend_options(legend)
          case legend.to_s
          when "hidden" then {legend: {show: false}}
          when "top" then {legend: {top: 0}}
          when "bottom" then {legend: {bottom: 0}}
          when "right" then {legend: {orient: "vertical", right: 0, top: "middle"}}
          else {}
          end
        end
      end
    end
  end
end

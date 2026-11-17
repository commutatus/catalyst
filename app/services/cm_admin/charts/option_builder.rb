module CmAdmin
  module Charts
    # Turns the data a dashboard method returns into an ECharts option hash. The result is plain JSON,
    # so it can be sent to the browser as a data attribute; host-registered JavaScript callbacks are
    # referenced by name with CmAdmin::Charts.js(:name) and resolved in the chart controller.
    #
    # Each chart type is drawn by a builder in `Builders`, from the rows `Normalizer` makes of the data.
    class OptionBuilder
      BUILDERS = {
        line: Builders::Cartesian,
        area: Builders::Cartesian,
        stacked_area: Builders::Cartesian,
        bar: Builders::Cartesian,
        horizontal_bar: Builders::Cartesian,
        stacked_bar: Builders::Cartesian,
        stacked_horizontal_bar: Builders::Cartesian,
        pie: Builders::Pie,
        donut: Builders::Pie,
        gauge: Builders::Gauge,
        grade_gauge: Builders::GradeGauge,
        progress_gauge: Builders::ProgressGauge,
        custom: Builders::Custom
      }.freeze

      ANIMATION_KEYS = {duration: :animationDuration, easing: :animationEasing}.freeze

      def self.normalize_type(chart_type)
        chart_type.to_s.delete_suffix("_chart").to_sym
      end

      def self.supported?(chart_type)
        BUILDERS.key?(normalize_type(chart_type))
      end

      # `x_label` and `y_label` name the axes. `unit` is appended to every value shown and `decimals` rounds
      # them. `colors` maps a series or category name to a colour. `highlight` (:max, :min or a category name)
      # draws one bar of a single series in colour and mutes the rest. `theme` names the theme the chart is
      # drawn with (see CmAdmin::Charts::Theme; false for none), whose colour list becomes the `palette` the
      # builders label and fade areas from — an explicit `palette` wins. `min`, `max` and `grades` belong to
      # the gauges. `animation` is false to turn the animation off, or {duration: milliseconds,
      # easing: "cubicOut"} to tune it; ECharts' own animation is used otherwise. `options` is a raw ECharts
      # option, merged over the result — plain data only, except "@name" formatter sentinels resolved
      # in the browser (see CmAdmin::Charts.js).
      def initialize(type:, data:, vertical: false, label: nil, min: 0, max: 100, grades: nil, x_label: nil, y_label: nil,
        unit: nil, decimals: nil, colors: nil, date_format: nil, highlight: nil, theme: nil, palette: nil, animation: nil, options: {})
        @type = self.class.normalize_type(type)
        builder = BUILDERS.fetch(@type) { raise ArgumentError, "Unsupported chart type: #{type.inspect}" }
        @options = (options || {}).deep_symbolize_keys
        reject_javascript!(@options)
        @animation = animation_option(animation)

        normalizer = Normalizer.new(date_format:)
        settings = Builders::Settings.new(
          type: @type, vertical: vertical.present?, label: effective_label(label), min: min || 0, max: max || 100, grades:, x_label:, y_label:,
          unit: unit.to_s, decimals:, colors: (colors || {}).to_h.transform_keys { |key| normalizer.label(key).to_s },
          highlight: normalized_highlight(highlight, normalizer),
          palette: Array(palette || Theme.find(Theme.name_for(theme))&.dig("color")), custom_legend: @options.key?(:legend)
        )
        rows = builder.raw_rows? ? Array.wrap(data) : normalizer.rows(data)
        @chart = builder.new(rows, settings)
      end

      def build
        deep_merge_options(@chart.build.merge(@animation), @options)
      end

      private

      # `options.series.label` merges over every series' built label, so it is part of the label
      # configuration the builders reason about: a position set only there must still drive the
      # formatter a label gets and the colour it is drawn in.
      def effective_label(label)
        raw = @options[:series].is_a?(Hash) ? @options[:series][:label] : nil
        return label unless raw.is_a?(Hash)
        return raw if label.nil?
        return label.merge(raw) if label.is_a?(Hash)

        label
      end

      # `highlight` names a category, so it is matched by its label, the way the data shows it:
      # "in_progress" hits the "In progress" bar. :max and :min pick the extreme bar instead.
      def normalized_highlight(highlight, normalizer)
        return highlight if highlight.nil? || %i[max min].include?(highlight)

        normalizer.label(highlight)
      end

      def animation_option(animation)
        case animation
        when nil, true then {}
        when false then {animation: false}
        when Hash then animation_settings(animation.symbolize_keys)
        else raise ArgumentError, "animation must be true, false or a hash with :duration and :easing, got #{animation.inspect}"
        end
      end

      def animation_settings(settings)
        unknown = settings.keys - ANIMATION_KEYS.keys
        raise ArgumentError, "animation takes :duration and :easing, got #{unknown.map(&:inspect).join(", ")}" if unknown.any?

        duration = settings[:duration]
        valid_duration = duration.nil? || (duration.is_a?(Numeric) && duration >= 0)
        raise ArgumentError, "animation duration must be a number of milliseconds, got #{duration.inspect}" unless valid_duration

        {animationDuration: duration, animationEasing: settings[:easing]&.to_s&.camelize(:lower)}.compact
      end

      def reject_javascript!(value, path = [])
        case value
        when Hash then value.each { |key, child| reject_javascript!(child, path + [key]) }
        when Array then value.each_with_index { |child, index| reject_javascript!(child, path + [index]) }
        else
          return unless value.is_a?(Proc) || value.class.name.to_s.start_with?("RailsCharts")

          raise ArgumentError, "Chart option #{path.join(".")} is JavaScript (#{value.class}). Chart options must be plain " \
                               "data: use unit:, decimals: or colors:, an ECharts string template such as \"{c}%\", " \
                               "or a registered JavaScript formatter via CmAdmin::Charts.js(:name)."
        end
      end

      # A hash given for an array (e.g. `series: {smooth: true}`) applies to every element of it.
      def deep_merge_options(base, override)
        base.merge(override) do |_key, old, new|
          if old.is_a?(Hash) && new.is_a?(Hash)
            deep_merge_options(old, new)
          elsif old.is_a?(Array) && new.is_a?(Hash)
            old.map { |item| item.is_a?(Hash) ? deep_merge_options(item, new) : item }
          else
            new
          end
        end
      end
    end
  end
end

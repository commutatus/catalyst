module CmAdmin
  module Charts
    module Builders
      # A half-circle gauge in coloured bands, one per grade, that names the grade the value falls in.
      # `grades` maps each grade to the highest value it covers, e.g. {"D" => 40, "C" => 60, "B" => 80, "A" => 100}.
      class GradeGauge < Gauge
        DEFAULT_GRADES = %w[D C B A].freeze
        # Worst to best, in CmAdmin's error, warning and positive colours. Bands pick evenly from this
        # scale, so any number of grades works.
        COLORS = %w[#f83636 #fd7e14 #ffc845 #86d6a6 #30c39e].freeze

        private

        def series
          super.deep_merge(
            startAngle: 180,
            endAngle: 0,
            center: ["50%", "70%"],
            radius: "100%",
            axisLine: {lineStyle: {width: 18, color: bands}},
            pointer: {itemStyle: {color: "auto"}},
            axisTick: {show: false},
            splitLine: {show: false},
            axisLabel: {distance: 26},
            title: {offsetCenter: [0, "45%"]},
            detail: {fontSize: 26, offsetCenter: [0, "20%"]},
            data: [{value:, name: [name, grade_for(value)].compact.join(": ")}]
          )
        end

        def grades
          @grades ||= if settings.grades.present?
            settings.grades.sort_by { |_grade, upto| upto }
          else
            step = (max - min) / DEFAULT_GRADES.size.to_f
            DEFAULT_GRADES.each_with_index.map { |grade, index| [grade, min + (step * (index + 1))] }
          end
        end

        def grade_for(value)
          return if value.nil?

          (grades.find { |_grade, upto| value <= upto } || grades.last).first.to_s
        end

        # ECharts colours the arc with [[fraction of the range, colour], ...].
        def bands
          span = (max - min).to_f
          last = COLORS.size - 1
          grades.each_with_index.map do |(_grade, upto), index|
            color = COLORS[(grades.size == 1) ? last : (index * last / (grades.size - 1.0)).round]
            [((upto - min) / span).clamp(0, 1).round(4), color]
          end
        end
      end
    end
  end
end

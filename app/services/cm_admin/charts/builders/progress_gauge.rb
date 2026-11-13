module CmAdmin
  module Charts
    module Builders
      # A ring that fills up to the value, with the value in the middle and a scale of ticks inside it.
      class ProgressGauge < Gauge
        FILL_COLOR = "#30c39e".freeze
        TICK_COLOR = "#c7ced5".freeze
        RING_WIDTH = 16

        private

        # The fill is a gauge's `progress` arc, which ECharts grows from the start of the dial. A fill made
        # from colour stops on the ring would be drawn once and never move.
        def series
          super.deep_merge(
            startAngle: 200,
            endAngle: -20,
            center: ["50%", "62%"],
            radius: "95%",
            splitNumber: 10,
            progress: {show: true, width: RING_WIDTH, roundCap: true, itemStyle: {color: colors[name.to_s] || FILL_COLOR}},
            axisLine: {roundCap: true, lineStyle: {width: RING_WIDTH, color: [[1, MUTED_COLOR]]}},
            axisTick: tick(length: 5).merge(splitNumber: 4),
            splitLine: tick(length: 9),
            axisLabel: {show: false},
            pointer: {show: false},
            title: {offsetCenter: [0, "28%"]},
            detail: {fontSize: 30, fontWeight: 600, offsetCenter: [0, "-5%"]}
          )
        end

        # Ticks sit just inside the ring.
        def tick(length:)
          {length:, distance: RING_WIDTH + 6, lineStyle: {color: TICK_COLOR, width: 2}}
        end
      end
    end
  end
end

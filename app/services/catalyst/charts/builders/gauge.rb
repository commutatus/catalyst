module Catalyst
  module Charts
    module Builders
      # A dial showing one value, as a number or a {"Name" => number} hash.
      class Gauge < Base
        def option
          {series: [series]}
        end

        private

        def series
          {type: "gauge", min:, max:, detail: {formatter: "{value}#{unit}", valueAnimation: true}, data: [{value:, name:}.compact]}
        end

        def name
          name_and_value.first
        end

        def value
          number(name_and_value.last)
        end

        def name_and_value
          @name_and_value ||= rows.first.is_a?(Array) ? rows.first : [nil, rows.first]
        end
      end
    end
  end
end

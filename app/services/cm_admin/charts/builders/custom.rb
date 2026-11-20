module CmAdmin
  module Charts
    module Builders
      # The data is a complete ECharts option, for chart types CmAdmin has no builder for.
      class Custom < Base
        def self.raw_rows?
          true
        end

        def option
          rows.first.to_h.deep_symbolize_keys
        end
      end
    end
  end
end

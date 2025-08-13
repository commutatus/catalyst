# frozen_string_literal: true

module CmAdmin
  module Dashboards
    class Chart
      attr_accessor :chart_name, :chart_type, :label, :display_if, :html_attrs, :col_size, :colors, :chart_options, :spec

      VALID_TYPES = %i[line pie column bar area scatter].freeze

      def initialize(chart_name, attributes = {})
        @chart_name = chart_name
        set_default_values
        assign_attributes(attributes)
      end

      def render(ar_object)
        raise ArgumentError, "Invalid chart type: #{@chart_type}" unless VALID_TYPES.include?(@chart_type)
        spec = @spec.to_h
        spec[:data] = { values: ar_object.send(chart_name) }

        <<~HTML
          <div class="chart">
            <h5 class="chart-title card-title mb-4 bold">#{@label}</h5>
            <div class="chart-content">
              #{Vega.render(spec)}
            </div>
          </div>
        HTML
      end

      private

      def assign_attributes(attributes)
        attributes.each do |key, value|
          setter = "#{key}="
          send(setter, value) if respond_to?(setter)
        end
      end

      def set_default_values
        self.display_if = ->(_arg) { true }
        self.col_size = 12
        self.colors = nil
        self.label = @chart_name.to_s.titleize
        self.chart_options = {}
      end
    end
  end
end

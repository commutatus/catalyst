# frozen_string_literal: true

module CmAdmin
  module Dashboards
    class Metric
      attr_accessor :field_name, :label, :display_if, :html_attrs, :field_type, :col_size, :precision

      def initialize(field_name, attributes = {})
        @field_name = field_name
        set_default_values
        assign_attributes(attributes)
      end

      def render(data)
        value_content = data.send(@field_name)
        formatted_value = case @field_type.to_sym
                          when :percentage
                            "#{format_number(value_content)}%"
                          when :integer
                            format_number(value_content)
                          when :big_number
                            format_number(value_content, format_big_numbers: true)
                          else
                            value_content
                          end
        <<~HTML
          <div class="metric">
            <h3>#{@label}</h3>
            <div class="metric-value">#{formatted_value.presence || 'N/A'}</div>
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
        self.col_size = 4
        self.field_type = :string
        self.label = @field_name.to_s.titleize
        self.html_attrs = {}
        self.precision = 1
      end

      def format_number(number, format_big_numbers: false)
        return number unless number.is_a?(Numeric)

        if format_big_numbers
          if number >= 1_000_000
            "#{(number / 1_000_000.0).round(1)}M"
          elsif number >= 1_000
            "#{(number / 1_000.0).round(1)}K"
          else
            number.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
          end
        else
          number.to_s.reverse.gsub(/(\d{3})(?=\d)/, '\\1,').reverse
        end
        number.round(precision)
      end
    end
  end
end

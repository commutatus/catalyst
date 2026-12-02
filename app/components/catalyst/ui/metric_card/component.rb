module Catalyst
  module UI
    module MetricCard
      # Give `previous` to have the change worked out, or `change` (a percentage) to state it.
      class Component < Catalyst::ApplicationComponent
        ALIGNMENTS = %i[left center right].freeze

        def initialize(value:, title: nil, description: nil, previous: nil, change: nil, period: "last period", align: :left)
          @align = validate_inclusion!(:align, (align.presence || :left).to_sym, ALIGNMENTS)
          @value = value
          @title = title
          @description = description
          @previous = previous
          @change = change ? change.to_f.round(1) : change_from(value, previous)
          @period = period
        end

        def formatted_value
          format_number(@value)
        end

        def change_label
          percent = "#{helpers.number_with_precision(@change.abs, precision: 1, strip_insignificant_zeros: true)}%"
          return percent if @change.zero?

          "#{@change.negative? ? "↓" : "↑"} #{percent}"
        end

        def change_color
          return :gray if @change.zero?

          @change.positive? ? :green : :red
        end

        def comparison
          "vs. #{format_number(@previous)} #{@period}" unless @previous.nil?
        end

        private

        def change_from(value, previous)
          return unless value.is_a?(Numeric) && previous.is_a?(Numeric) && !previous.zero?

          ((value - previous) * 100.0 / previous.abs).round(1)
        end

        def format_number(number)
          number.is_a?(Numeric) ? helpers.number_with_delimiter(number) : number.to_s
        end
      end
    end
  end
end

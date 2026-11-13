module CmAdmin
  module UI
    module MetricCard
      # One headline number, optionally compared with an earlier one:
      #
      #   Page views
      #   16,431  [↑ 15.5%]
      #   vs. 14,226 last period
      #
      # Give `previous` to have the change worked out, or `change` (a percentage) to state it.
      # `align` sets the alignment of everything in the card: :left (the default), :center or :right.
      class Component < CmAdmin::ApplicationComponent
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
          return "#{helpers.number_with_precision(@change.abs, precision: 1, strip_insignificant_zeros: true)}%" if @change.zero?

          "#{@change.negative? ? "↓" : "↑"} #{helpers.number_with_precision(@change.abs, precision: 1, strip_insignificant_zeros: true)}%"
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

module Catalyst
  module Testing
    # Writes the Ruby code of a value that a column accepts, such as "Date.current" or "\"Blog post title\"".
    class SampleValue
      TEXT_TYPES = %i[string text citext].freeze
      NUMBER_TYPES = %i[integer bigint decimal float].freeze
      LITERALS = [String, Symbol, Numeric, TrueClass, FalseClass].freeze
      COUNTER = "\#{n}".freeze
      COUNTER_LENGTH = 4

      def initialize(column, rules)
        @column = column
        @rules = rules
      end

      def fixed
        return ":#{enum_values.first}" if enum_values.any?
        return allowed_values.first.inspect if LITERALS.any? { |type| type === allowed_values.first }
        return "[]" if @column.try(:array?)

        case @column.type
        when *TEXT_TYPES then text
        when *NUMBER_TYPES then number.to_s
        when :boolean then "false"
        when :date then "Date.current"
        when :datetime, :timestamptz, :time then "Time.current"
        when :json, :jsonb, :hstore then "{key: \"value\"}"
        when :uuid then "SecureRandom.uuid"
        else "nil"
        end
      end

      # A value that differs for each n of a sequence, or nil for a type that cannot count.
      def numbered
        case @column.type
        when *TEXT_TYPES then text(COUNTER)
        when *NUMBER_TYPES then "n"
        when :date then "Date.current + n"
        when :datetime, :timestamptz then "Time.current + n.minutes"
        when :uuid then "SecureRandom.uuid"
        end
      end

      private

      def name = @column.name

      def options(kind) = @rules.options(name, kind)

      def enum_values = @rules.klass.defined_enums.fetch(name, {}).keys

      def allowed_values
        values = options(:inclusion)[:in]
        values.is_a?(Array) ? values : []
      end

      def text(counter = nil)
        content =
          case name
          when /email\z/ then "#{name.dasherize}#{counter}@example.com"
          when /(\A|_)(url|link|website)\z/ then "https://example.com/#{counter}"
          when /phone|mobile/ then counter ? "98765\#{n.to_s.rjust(5, \"0\")}" : "9876543210"
          else label(counter)
          end
        "\"#{content}\""
      end

      def label(counter)
        length = options(:length)
        minimum = length[:is] || length[:minimum] || 0
        maximum = [length[:is], length[:maximum], @column.limit].compact.min

        words = "#{@rules.klass.model_name.human} #{name.humanize.downcase}".squish.ljust(minimum, "x")
        return [words, counter].compact.join(" ") if maximum.nil?

        room = counter ? maximum - COUNTER_LENGTH : maximum
        "#{words.first([room, 1].max)}#{counter}"
      end

      # A limit can also be a method or a lambda, which has no value to read here.
      def number
        limits = options(:numericality)
        range = limits[:in] if limits[:in].is_a?(Range)
        minimum = [range&.begin, limits[:greater_than_or_equal_to], limits[:equal_to], shift(limits[:greater_than], 1)].grep(Numeric).first
        maximum = [range&.end, limits[:less_than_or_equal_to], limits[:equal_to], shift(limits[:less_than], -1)].grep(Numeric).first
        [[minimum, 1].compact.max, maximum].compact.min
      end

      def shift(limit, step) = (limit + step if limit.is_a?(Numeric))
    end
  end
end

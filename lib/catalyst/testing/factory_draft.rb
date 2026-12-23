require "catalyst/testing/records"

module Catalyst
  module Testing
    # Drafts a FactoryBot factory or a Fabrication fabricator from a model's columns, enums, validations and
    # required associations. Optional attributes are left out.
    class FactoryDraft
      STYLES = %i[factory_bot fabrication].freeze
      IGNORED_COLUMNS = %w[created_at updated_at].freeze
      TEST_PASSWORD = "Test-Passw0rd!".freeze

      attr_reader :klass, :style

      def initialize(klass, style: :factory_bot)
        raise ArgumentError, "style must be one of #{STYLES.join(", ")}, got #{style.inspect}" unless STYLES.include?(style)

        @klass = klass
        @style = style
      end

      def name = Records.name_for(klass)

      def path
        fabrication? ? "spec/fabricators/#{name}_fabricator.rb" : "spec/factories/#{name.to_s.pluralize}.rb"
      end

      def source
        lines = association_lines + attribute_lines + password_lines
        return "Fabricator(:#{name}#{class_option("class_name")}) do\n#{indent(lines, 2)}end\n" if fabrication?

        "FactoryBot.define do\n  factory :#{name}#{class_option("class")} do\n#{indent(lines, 4)}  end\nend\n"
      end

      # The classes of the required associations, which need factories of their own.
      def dependencies = required_associations.map(&:klass).uniq - [klass]

      private

      def fabrication? = style == :fabrication

      def class_option(key)
        (name.to_s.classify == klass.name) ? "" : ", #{key}: \"#{klass.name}\""
      end

      def indent(lines, width) = lines.map { |line| "#{" " * width}#{line}\n" }.join

      # A polymorphic association has no single class to build, so it is left for the developer.
      def required_associations
        @required_associations ||= klass.reflect_on_all_associations(:belongs_to).reject(&:polymorphic?).select do |reflection|
          presence?(reflection.name) || presence?(reflection.foreign_key) || required_column?(klass.columns_hash[reflection.foreign_key.to_s])
        end
      end

      def association_lines
        required_associations.map do |reflection|
          factory = Records.existing_name(reflection.klass) || Records.name_for(reflection.klass)
          next "#{reflection.name} { Fabricate(:#{factory}) }" if fabrication?

          (factory == reflection.name) ? reflection.name.to_s : "association :#{reflection.name}, factory: :#{factory}"
        end
      end

      def attribute_lines
        klass.columns.reject { |column| ignored?(column) }.filter_map do |column|
          next unless presence?(column.name) || required_column?(column)

          unique?(column.name) ? unique_line(column) : "#{column.name} { #{value_for(column)} }"
        end
      end

      def password_lines
        return [] unless klass.method_defined?(:password=) && (klass.column_names & %w[password_digest encrypted_password]).any?

        names = klass.method_defined?(:password_confirmation=) ? %w[password password_confirmation] : %w[password]
        names.map { |attribute| "#{attribute} { #{TEST_PASSWORD.inspect} }" }
      end

      def ignored?(column)
        associations = klass.reflect_on_all_associations(:belongs_to)
        ignored = IGNORED_COLUMNS + [klass.primary_key, klass.inheritance_column, "password_digest", "encrypted_password"] +
          associations.map { |reflection| reflection.foreign_key.to_s } + associations.filter_map { |reflection| reflection.foreign_type&.to_s }
        ignored.include?(column.name) || state_machine?(column.name)
      end

      # Catalyst sets the initial state itself.
      def state_machine?(attribute) = Catalyst::Model.find_by(name: klass.name)&.state_machine_states(attribute).present?

      def required_column?(column) = column.present? && !column.null && column.default.nil? && column.default_function.nil?

      def unique_line(column)
        value = unique_value(column)
        return "#{column.name} { #{value_for(column)} }" if value.nil?

        fabrication? ? "#{column.name} { sequence(:#{column.name}, 1) { |n| #{value} } }" : "sequence(:#{column.name}) { |n| #{value} }"
      end

      def unique_value(column)
        case column.type
        when :string, :text, :citext then text_value(column, suffix: "\#{n}")
        when :integer, :bigint, :decimal, :float then "n"
        when :date then "Date.current + n"
        when :datetime, :timestamptz then "Time.current + n.minutes"
        when :uuid then "SecureRandom.uuid"
        end
      end

      def value_for(column)
        enum = klass.defined_enums[column.name]
        return ":#{enum.keys.first}" if enum.present?

        allowed = options_of(column.name, :inclusion)[:in]
        return allowed.first.inspect if allowed.is_a?(Array) && literal?(allowed.first)
        return "[]" if column.respond_to?(:array?) && column.array?

        case column.type
        when :string, :text, :citext then text_value(column)
        when :integer, :bigint, :decimal, :float then number_value(column.name).to_s
        when :boolean then "false"
        when :date then "Date.current"
        when :datetime, :timestamptz, :time then "Time.current"
        when :json, :jsonb, :hstore then "{key: \"value\"}"
        when :uuid then "SecureRandom.uuid"
        else "nil"
        end
      end

      def text_value(column, suffix: "")
        return "\"#{column.name.dasherize}#{suffix}@example.com\"" if column.name.end_with?("email")
        return "\"https://example.com/#{suffix}\"" if column.name.match?(/(\A|_)(url|link|website)\z/)
        return "\"98765#{suffix.empty? ? "43210" : "\#{n.to_s.rjust(5, \"0\")}"}\"" if column.name.match?(/phone|mobile/)

        length = options_of(column.name, :length)
        minimum = length[:is] || length[:minimum]
        maximum = [length[:is], length[:maximum], column.limit].compact.min
        text = "#{klass.model_name.human} #{column.name.humanize.downcase}".squish
        text = text.ljust(minimum, "x") if minimum
        text = text.first([maximum - (suffix.empty? ? 0 : 4), 1].max) if maximum
        "\"#{text}#{" " if suffix.present? && maximum.nil?}#{suffix}\""
      end

      def number_value(attribute)
        options = options_of(attribute, :numericality)
        minimum = options[:greater_than_or_equal_to] || options[:equal_to] || (options[:greater_than].is_a?(Numeric) ? options[:greater_than] + 1 : nil)
        minimum = options[:in].begin if options[:in].is_a?(Range)
        value = minimum.is_a?(Numeric) ? [minimum, 1].max : 1
        maximum = options[:less_than_or_equal_to] || (options[:less_than].is_a?(Numeric) ? options[:less_than] - 1 : nil)
        maximum.is_a?(Numeric) ? [value, maximum].min : value
      end

      def literal?(value) = [String, Symbol, Numeric, TrueClass, FalseClass].any? { |type| value.is_a?(type) }

      def options_of(attribute, kind)
        klass._validators[attribute.to_sym].select { |validator| validator.kind == kind }.map(&:options).reduce({}, :merge)
      end

      def presence?(attribute)
        blank_when_new.include?(attribute.to_sym) || klass._validators[attribute.to_sym].any? do |validator|
          validator.kind == :presence && validator.options.values_at(:if, :unless, :on).none?
        end
      end

      # Asking a new record is the only way to know whether a conditional validation applies to it.
      def blank_when_new
        @blank_when_new ||= begin
          record = klass.new
          record.valid?
          record.errors.select { |error| error.type == :blank }.map(&:attribute)
        rescue
          []
        end
      end

      def unique?(attribute)
        klass._validators[attribute.to_sym].any? { |validator| validator.kind == :uniqueness } ||
          klass.connection.indexes(klass.table_name).any? { |index| index.unique && index.columns == [attribute] }
      end
    end
  end
end

require "catalyst/testing/records"
require "catalyst/testing/model_rules"
require "catalyst/testing/sample_value"

module Catalyst
  module Testing
    # Drafts a FactoryBot factory or a Fabrication fabricator with what a model requires. Optional attributes are left out.
    class FactoryDraft
      STYLES = %i[factory_bot fabrication].freeze
      PASSWORD_COLUMNS = %w[password_digest encrypted_password].freeze
      IGNORED_COLUMNS = %w[created_at updated_at].freeze
      TEST_PASSWORD = "Test-Passw0rd!".freeze

      attr_reader :klass, :style

      def initialize(klass, style: :factory_bot)
        raise ArgumentError, "style must be one of #{STYLES.join(", ")}, got #{style.inspect}" unless STYLES.include?(style)

        @klass = klass
        @style = style
        @rules = ModelRules.new(klass)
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
      def dependencies = @rules.required_associations.map(&:klass).uniq - [klass]

      private

      def fabrication? = style == :fabrication

      def class_option(key)
        (name.to_s.classify == klass.name) ? "" : ", #{key}: \"#{klass.name}\""
      end

      def indent(lines, width) = lines.map { |line| "#{" " * width}#{line}\n" }.join

      def association_lines
        @rules.required_associations.map do |association|
          factory = Records.existing_name(association.klass) || Records.name_for(association.klass)
          next "#{association.name} { Fabricate(:#{factory}) }" if fabrication?

          (factory == association.name) ? association.name.to_s : "association :#{association.name}, factory: :#{factory}"
        end
      end

      def attribute_lines
        klass.columns.reject { |column| set_elsewhere?(column.name) }
          .select { |column| @rules.required?(column.name) }.map { |column| attribute_line(column) }
      end

      def attribute_line(column)
        sample = SampleValue.new(column, @rules)
        numbered = sample.numbered if @rules.unique?(column.name)
        return "#{column.name} { #{sample.fixed} }" if numbered.nil?
        return "#{column.name} { sequence(:#{column.name}, 1) { |n| #{numbered} } }" if fabrication?

        "sequence(:#{column.name}) { |n| #{numbered} }"
      end

      def password_lines
        return [] unless klass.method_defined?(:password=) && klass.column_names.intersect?(PASSWORD_COLUMNS)

        %w[password password_confirmation].select { |attribute| klass.method_defined?("#{attribute}=") }
          .map { |attribute| "#{attribute} { #{TEST_PASSWORD.inspect} }" }
      end

      # By Rails, by an association or password line, or by Catalyst: it gives a state_machine its first state.
      def set_elsewhere?(column_name)
        columns_set_elsewhere.include?(column_name) ||
          Catalyst::Model.find_by(name: klass.name)&.state_machine_states(column_name).present?
      end

      def columns_set_elsewhere
        @columns_set_elsewhere ||= begin
          associations = klass.reflect_on_all_associations(:belongs_to)
          links = associations.flat_map { |association| [association.foreign_key, association.foreign_type] }.compact.map(&:to_s)
          [klass.primary_key, klass.inheritance_column, *IGNORED_COLUMNS, *PASSWORD_COLUMNS, *links]
        end
      end
    end
  end
end

module Catalyst
  module Testing
    # What a model's columns and validations ask of a new record.
    class ModelRules
      attr_reader :klass

      def initialize(klass)
        @klass = klass
      end

      # A polymorphic association has no single class to build, so it is left for the developer.
      def required_associations
        @required_associations ||= klass.reflect_on_all_associations(:belongs_to).reject(&:polymorphic?)
          .select { |association| validates_presence?(association.name) || required?(association.foreign_key) }
      end

      def required?(attribute)
        validates_presence?(attribute) || column_needs_value?(klass.columns_hash[attribute.to_s])
      end

      def unique?(attribute)
        validators(attribute, :uniqueness).any? ||
          klass.connection.indexes(klass.table_name).any? { |index| index.unique && index.columns == [attribute] }
      end

      # The options of every validation of this kind, such as {maximum: 12} for :length.
      def options(attribute, kind) = validators(attribute, kind).map(&:options).reduce({}, :merge)

      private

      def validators(attribute, kind)
        klass._validators[attribute.to_sym].select { |validator| validator.kind == kind }
      end

      def validates_presence?(attribute)
        blank_when_new.include?(attribute.to_sym) ||
          validators(attribute, :presence).any? { |validator| validator.options.values_at(:if, :unless, :on).none? }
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

      def column_needs_value?(column)
        column.present? && !column.null && column.default.nil? && column.default_function.nil?
      end
    end
  end
end

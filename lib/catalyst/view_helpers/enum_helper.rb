module Catalyst
  module ViewHelpers
    module EnumHelper
      def method_missing(method_name, *args, &block)
        if method_name.to_s.end_with?("_for_select")
          pairs = enum_select_pairs(method_name.to_s.delete_suffix("_for_select"), args.first)
          return pairs if pairs
        end
        super
      end

      def respond_to_missing?(method_name, include_private = false)
        (method_name.to_s.end_with?("_for_select") && enum_models_for(method_name.to_s.delete_suffix("_for_select")).any?) || super
      end

      private

      def enum_select_pairs(field_name, record = nil)
        models = enum_models_for(field_name)
        ct_model = models.find { |model| enum_record_matches?(record, model.ar_model) } || models.first
        return unless ct_model

        ct_model.ar_model.public_send(field_name.pluralize).keys.map { |key| [key.titleize, key] }
      end

      def enum_models_for(field_name)
        Catalyst.config.catalyst_models.select { |model| model.ar_model.defined_enums.key?(field_name) }
      end

      def enum_record_matches?(record, ar_model)
        record.is_a?(ar_model) || record == ar_model
      end
    end
  end
end

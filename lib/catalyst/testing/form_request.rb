require "catalyst/testing/dsl"
require "catalyst/testing/paths"
require "catalyst/testing/form_fields"

module Catalyst
  module Testing
    # Turns the attributes a spec passes into the params a new or edit form submits.
    class FormRequest
      NESTED_CONTROL_KEYS = %w[id _destroy].freeze

      attr_reader :ct_model, :record, :form_action

      def initialize(target, form_action_name, attributes)
        @ct_model = Dsl.model(target)
        @record = target if target.is_a?(ActiveRecord::Base)
        @form_action = Dsl.action(@ct_model, form_action_name)
        @attributes = attributes.to_h.transform_keys(&:to_s)
        @entries = FormFields.for(@ct_model, @form_action.name)
      end

      def submit_action = Dsl.action(ct_model, (form_action.name == "new") ? :create : :update)

      def verb = submit_action.verb.to_s.downcase.to_sym

      def path = Paths.action(ct_model, submit_action, record)

      def params
        params = {ct_model.name.underscore => form_params}
        # A progressive form saves on its last step; the steps before it only validate and move on.
        params[:step] = form_action.steps.size - 1 if form_action.progressive?
        params
      end

      private

      def form_params
        @attributes.to_h do |name, value|
          entry = top_level_entry(name)
          entry&.field.is_a?(Catalyst::Models::NestedField) ? ["#{name}_attributes", nested_params(name, value)] : [name, value]
        end
      end

      # A form that declares no fields renders every column, and one with dynamic_fields declares them
      # while it renders, so in both cases there is nothing to check a name against.
      def top_level_entry(name)
        return if @entries.empty?

        top_level = @entries.reject(&:nested?)
        entry = top_level.find { |candidate| candidate.name.to_s == name }
        return entry if entry || FormFields.dynamic?(ct_model, form_action.name)

        raise ArgumentError, Dsl.unknown(ct_model, "form field on :#{form_action.name}", name, top_level.map(&:name))
      end

      def nested_params(name, value)
        rows = value.is_a?(Hash) ? [value] : Array(value)
        declared = @entries.select { |entry| entry.nested_in.to_s == name }.map { |entry| entry.name.to_s }
        rows.each_with_index.to_h do |row, index|
          row = row.to_h.transform_keys(&:to_s)
          unknown = row.keys - declared - NESTED_CONTROL_KEYS
          if unknown.any?
            raise ArgumentError, Dsl.unknown(ct_model, "form field in :#{name} on :#{form_action.name}", unknown.first, declared)
          end

          [index.to_s, row]
        end
      end
    end
  end
end

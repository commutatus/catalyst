require "nokogiri"
require "catalyst/testing/form_fields"

module Catalyst
  module Testing
    # The fields a new or edit form renders for the signed-in user and the record's current state.
    class FormPage
      attr_reader :cm_model, :action, :response

      def initialize(cm_model, action, response)
        @cm_model = cm_model
        @action = action
        @response = response
      end

      def document = @document ||= Nokogiri::HTML5(response.body)

      def declared_field!(name)
        declared = FormFields.for(cm_model, action.name).map { |entry| entry.name.to_s }
        return name.to_s if declared.empty? || declared.include?(name.to_s) || FormFields.dynamic?(cm_model, action.name)

        raise ArgumentError, Dsl.unknown(cm_model, "form field on :#{action.name}", name, declared)
      end

      def field_names = inputs.map { |input| field_name_of(input) }.uniq

      def field?(name) = inputs_for(name).any?

      def hidden?(name)
        inputs_for(name).any? && inputs_for(name).all? { |input| input["type"] == "hidden" || input.key?("hidden") }
      end

      def disabled?(name)
        inputs_for(name).any? do |input|
          input["disabled"] || input.ancestors(".form-field").first&.[]("class").to_s.split.include?("disabled")
        end
      end

      def denied? = response.redirect? && response.location.to_s.include?(Paths.access_denied)

      private

      def param_key = cm_model.name.underscore

      def inputs = document.css("[name^='#{param_key}[']")

      def inputs_for(name) = inputs.select { |input| [name.to_s, "#{name}_attributes"].include?(field_name_of(input)) }

      def field_name_of(input) = input["name"][/\A#{Regexp.escape(param_key)}\[([^\]]+)\]/, 1]
    end
  end
end

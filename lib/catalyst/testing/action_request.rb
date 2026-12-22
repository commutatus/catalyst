require "catalyst/testing/dsl"
require "catalyst/testing/paths"
require "catalyst/testing/form_fields"

module Catalyst
  module Testing
    # Works out how a custom or bulk action is submitted: verb, path, param key and the Referer the engine redirects to.
    class ActionRequest
      FORM_DISPLAY_TYPES = %w[form_modal form_page].freeze
      PAGE_DISPLAY_TYPES = %w[page link].freeze

      attr_reader :ct_model, :action, :record

      def self.custom(target, action_name, params: {})
        new(target, action_name, params:).tap(&:validate_custom!)
      end

      def self.bulk(model, action_name, records, params: {})
        new(model, action_name, params:, records: Array(records).flatten).tap(&:validate_bulk!)
      end

      def initialize(target, action_name, params: {}, records: nil)
        @ct_model = Dsl.model(target)
        @record = target if target.is_a?(ActiveRecord::Base)
        @action = Dsl.action(@ct_model, action_name)
        @params = (params || {}).to_h
        @records = records
      end

      def verb = submit_action.verb.to_s.downcase.to_sym

      def path = Paths.action(ct_model, submit_action, record)

      def params
        request_params = form_params.empty? ? {} : {ct_model.name.underscore => form_params}
        request_params[:selected_ids] = @records.map { |record| Paths.record_id(record) }.join(",") if @records
        request_params
      end

      # Custom actions redirect back to the Referer, and bulk actions validate the selection against it.
      def headers = {"Referer" => referer}

      def modal_path = Paths.modal(ct_model, action, record)

      def form? = FORM_DISPLAY_TYPES.include?(action.display_type.to_s)

      def form_page? = action.display_type.to_s == "form_page"

      def validate_custom!
        if action.action_type.to_s == "bulk_action"
          raise ArgumentError, "#{label} is a bulk action: use catalyst_run_bulk(#{ct_model.name}, :#{action.name}, records)"
        end
        raise ArgumentError, "#{label} is not a custom action" unless action.action_type.to_s == "custom"
        if PAGE_DISPLAY_TYPES.include?(action.display_type.to_s)
          raise ArgumentError, "#{label} opens a page and has nothing to run: request it with `get catalyst_path(...)`"
        end

        validate_form_params!
      end

      def validate_bulk!
        unless action.action_type.to_s == "bulk_action"
          raise ArgumentError, "#{label} is not a bulk action: use catalyst_run(record, :#{action.name})"
        end

        validate_form_params!
      end

      def label = "#{ct_model.name} action :#{action.name}"

      private

      def submit_action
        return action unless form_page?

        ct_model.find_action("#{action.name}_update") ||
          raise(ArgumentError, "#{label} is a form page without an on_submit block, so it cannot be submitted")
      end

      def form_params = @params

      def validate_form_params!
        return if @params.empty?
        raise ArgumentError, "#{label} has no form, so it takes no params" unless form?

        declared = FormFields.names(ct_model, action.name)
        unknown = @params.keys.map(&:to_s) - declared
        return if unknown.empty? || FormFields.dynamic?(ct_model, action.name)

        raise ArgumentError, Dsl.unknown(ct_model, "form field on :#{action.name}", unknown.first, declared)
      end

      def referer
        show = ct_model.find_action("show")
        return Paths.action(ct_model, show, record) if record && show

        Paths.action(ct_model, Dsl.action(ct_model, :index))
      end
    end
  end
end

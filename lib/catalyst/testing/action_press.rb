require "catalyst/testing/action_request"
require "catalyst/testing/record_variants"

module Catalyst
  module Testing
    # A custom or bulk action that has a button to press.
    class ActionPress
      ACTION_TYPES = %w[custom bulk_action].freeze
      DISPLAY_TYPES = %w[button icon_only modal form_modal form_page].freeze

      attr_reader :ct_model, :action

      def self.all_for(ct_model)
        ct_model.available_actions.map { |action| new(ct_model, action) }.select(&:pressable?)
      end

      def initialize(ct_model, action)
        @ct_model = ct_model
        @action = action
      end

      def id = "#{ct_model.name}##{action.name}"

      def bulk? = action.action_type.to_s == "bulk_action"

      def member? = !bulk? && Paths.member?(action)

      def matches?(patterns) = Testing.listed?(patterns, id, ct_model.name)

      def pressable?
        return false unless ACTION_TYPES.include?(action.action_type.to_s) && DISPLAY_TYPES.include?(action.display_type.to_s)

        action.display_type.to_s != "form_page" || ct_model.find_action("#{action.name}_update").present?
      end

      # The given record when the action is offered for it, or else a new one in another state, or nil.
      def offered_record(record, user:)
        return record if !member? || offered?(record, user)

        RecordVariants.new(record.class, user:).find { |variant| offered?(variant, user) }
      end

      private

      # Calls display_if directly, because Action#offered_for? hides an error in it.
      def offered?(record, user) = ::Current.set(user:) { action.display_if.call(record) }
    end
  end
end

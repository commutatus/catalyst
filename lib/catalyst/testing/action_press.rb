require "catalyst/testing/action_request"

module Catalyst
  module Testing
    # Which actions a user can press, and records they are offered for.
    module ActionPress
      DISPLAY_TYPES = %w[button icon_only modal form_modal form_page].freeze

      # Errors that come from a mistake in the code. Any other failure may be the action refusing the record.
      CRASHES = [
        NameError, TypeError, ArgumentError, IndexError, ZeroDivisionError, FrozenError, ActiveRecord::StatementInvalid,
        ActiveRecord::RecordNotFound, ActiveRecord::AssociationTypeMismatch, ActionView::Template::Error,
        ActionController::UrlGenerationError
      ].freeze

      Action = Struct.new(:ct_model, :action) do
        def id = "#{ct_model.name}##{action.name}"

        def bulk? = action.action_type.to_s == "bulk_action"

        def member? = !bulk? && Paths.member?(action)

        def matches?(patterns) = Array(patterns).any? { |pattern| pattern === id || pattern === ct_model.name }
      end

      module_function

      def actions_for(ct_model)
        ct_model.available_actions.select { |action| pressable?(ct_model, action) }.map { |action| Action.new(ct_model, action) }
      end

      def pressable?(ct_model, action)
        return false unless %w[custom bulk_action].include?(action.action_type.to_s) && DISPLAY_TYPES.include?(action.display_type.to_s)

        action.display_type.to_s != "form_page" || ct_model.find_action("#{action.name}_update").present?
      end

      def crash?(error) = CRASHES.any? { |type| type === error }

      # A failed query breaks the transaction a spec runs in, so the request ends in a 500 that no longer names the query.
      def failed_queries
        errors = []
        subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| errors << payload[:exception_object] }
        yield
        errors.compact
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end

      # The record itself when the action is offered for it, or else a new one in another state. display_if is called
      # directly, because Action#offered_for? hides an error in it.
      def offered_record(press, record, user:)
        return record unless press.member?

        offered = ->(candidate) { ::Current.set(user:) { press.action.display_if.call(candidate) } }
        return record if offered.call(record)

        records_in_other_states(record, user).find(&offered)
      end

      def records_in_other_states(record, user)
        name = Records.existing_name(record.class)
        return [] if name.nil?

        [*owners(record.class, user), *states(record.class), *workflow_states(record.class)].lazy.filter_map do |attributes|
          ActiveRecord::Base.transaction(requires_new: true) { Records.create(name, **attributes) }
        rescue
          nil
        end
      end

      # Some actions are only offered to the user the record belongs to.
      def owners(klass, user)
        klass.reflect_on_all_associations(:belongs_to).reject(&:polymorphic?)
          .select { |reflection| user.is_a?(reflection.klass) }.map { |reflection| {reflection.name => user} }
      end

      def states(klass)
        enums = klass.defined_enums.flat_map { |attribute, values| values.keys.map { |value| {attribute.to_sym => value} } }
        booleans = klass.columns.select { |column| column.type == :boolean }.flat_map { |column| [{column.name.to_sym => true}, {column.name.to_sym => false}] }
        enums + booleans
      end

      # Every combination, as one state_machine can depend on another: a payment is only made once a claim is approved.
      def workflow_states(klass)
        machines = klass.try(:state_machine_definitions).to_a
        return [] if machines.empty?

        choices = machines.map { |machine| machine.states.map { |state| [machine.column, state] } }
        choices.first.product(*choices.drop(1)).map(&:to_h)
      end
    end
  end
end

require "catalyst/testing/records"

module Catalyst
  module Testing
    # Finds a record in the state an action needs, by building one record for each state its class can be in.
    class RecordVariants
      def initialize(klass, user:)
        @klass = klass
        @user = user
        @factory = Records.existing_name(klass)
      end

      # The first record the block accepts, or nil. A state the factory cannot build is passed over.
      def find(&)
        return if @factory.nil?

        [*owned_by_user, *column_states, *workflow_states].lazy.filter_map { |attributes| build(attributes) }.find(&)
      end

      private

      def build(attributes)
        ActiveRecord::Base.transaction(requires_new: true) { Records.create(@factory, **attributes) }
      rescue
        nil
      end

      # Some actions are only offered to the user the record belongs to.
      def owned_by_user
        @klass.reflect_on_all_associations(:belongs_to).reject(&:polymorphic?)
          .select { |association| @user.is_a?(association.klass) }.map { |association| {association.name => @user} }
      end

      def column_states
        choices = @klass.defined_enums.transform_values(&:keys)
        @klass.columns.each { |column| choices[column.name] = [true, false] if column.type == :boolean }
        choices.flat_map { |attribute, values| values.map { |value| {attribute.to_sym => value} } }
      end

      # Every combination, as one state_machine can depend on another: a payment is only made once a claim is approved.
      def workflow_states
        first, *others = @klass.try(:state_machine_definitions).to_a.map do |machine|
          machine.states.map { |state| [machine.column, state] }
        end
        first.to_a.product(*others).map(&:to_h)
      end
    end
  end
end

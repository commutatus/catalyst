module Catalyst
  module StateMachine
    extend ActiveSupport::Concern

    class Definition
      Callback = Struct.new(:from, :to, :handler, :after_commit) do
        def matches?(from_state, to_state)
          (from.empty? || from.include?(from_state)) && (to.empty? || to.include?(to_state))
        end
      end

      Action = Struct.new(:to, :options, :form_block) do
        def action_name(column) = "#{column}_to_#{to}"

        def bulk_action_name(column) = "bulk_#{action_name(column)}"

        def display_name = options[:display_name] || to.to_s.titleize

        def allow_bulk? = options[:allow_bulk].present?

        def admin? = !options[:background]
      end

      ACTION_OPTIONS = %i[display_name call allow_bulk icon_name icon_style display_if modal_configuration
        success_message error_message background].freeze

      attr_reader :model, :column, :initial

      def initialize(model, column, initial:, background: false)
        @model = model
        @column = column.to_sym
        @initial = initial&.to_sym
        @background = background
        @transitions = Hash.new { |hash, key| hash[key] = [] }
        @actions = {}
        @callbacks = {before: [], after: []}
      end

      def transition(target, from:, **options, &form_block)
        unknown = options.keys - ACTION_OPTIONS
        raise ArgumentError, "Unknown option(s) #{unknown.to_sentence} for transition on #{model.name}.#{column}" if unknown.any?

        target = target.to_sym
        Array(from).each { |state| @transitions[state.to_sym] |= [target] }

        # A state reached from several places is still one admin action; later declarations add to it.
        existing = @actions[target]
        @actions[target] = Action.new(target, existing&.options.to_h.merge(options), form_block || existing&.form_block)
      end

      def before_transition(method_name = nil, from: [], to: [], &)
        add_callback(:before, method_name, from:, to:, after_commit: false, &)
      end

      # after_commit: true defers the callback until the outermost transaction commits, for side effects
      # (emails, jobs) that must not run when the transition is rolled back.
      def after_transition(method_name = nil, from: [], to: [], after_commit: false, &)
        add_callback(:after, method_name, from:, to:, after_commit:, &)
      end

      def admin? = !@background

      def admin_actions = @actions.values.select(&:admin?)

      def states
        enum_values = model.defined_enums[column.to_s]
        return enum_values.keys.map(&:to_sym) if enum_values

        [initial, *@transitions.keys, *@transitions.values.flatten].compact.uniq
      end

      def targets_from(state) = @transitions.fetch(state&.to_sym, [])

      def allowed?(from, to) = targets_from(from).include?(to&.to_sym)

      def invalid_transition_message(from, to)
        "can't change from #{from.to_s.humanize.downcase} to #{to.to_s.humanize.downcase}"
      end

      def run_callbacks(kind, record, from, to)
        @callbacks[kind].select { |callback| callback.matches?(from, to) }.each do |callback|
          run = -> { record.instance_exec(from, to, &callback.handler) }
          callback.after_commit ? ActiveRecord.after_all_transactions_commit(&run) : run.call
        end
      end

      private

      def add_callback(kind, method_name, from:, to:, after_commit:, &block)
        raise ArgumentError, "#{kind}_transition needs a method name or a block" unless method_name || block

        handler = block || ->(*) { send(method_name) }
        @callbacks[kind] << Callback.new(Array(from).map(&:to_sym), Array(to).map(&:to_sym), handler, after_commit)
      end
    end

    # Reads the state_machine lines of a `catalyst do` block as soon as the model calls `catalyst`. The rest of
    # the block is deferred, and skipped in db:/assets: tasks and generators, but the transition rules must
    # exist wherever the model is used: migrations and seeds included. Every other call is ignored here.
    class Collector < BasicObject
      def self.collect(model, &block)
        new(model).instance_eval(&block)
      rescue
        # The block runs again in full later, and its state_machine lines register the machines then.
        nil
      end

      def initialize(model)
        @model = model
      end

      def state_machine(...) = @model.state_machine(...)

      def lambda(&) = ::Kernel.lambda(&)

      def proc(&) = ::Kernel.proc(&)

      def method_missing(*) = nil

      def respond_to_missing?(*) = true
    end

    included do
      class_attribute :state_machines, instance_writer: false, default: {}

      before_validation :assign_initial_states, on: :create
      validate :validate_state_transitions
    end

    class_methods do
      def state_machine(column = :status, initial: nil, background: false, &)
        definition = Definition.new(self, column, initial:, background:)
        definition.instance_eval(&) if block_given?
        self.state_machines = state_machines.merge(definition.column => definition)
        definition
      end
    end

    def transition_to!(state, on: nil, **attributes)
      snapshot = attribute_names.to_h { |name| [name, [self[name], attribute_in_database(name)].deep_dup] }
      definition = state_machine_definition(on)
      from = self[definition.column]&.to_sym
      to = state.to_sym

      transaction do
        definition.run_callbacks(:before, self, from, to)
        update!(attributes.merge(definition.column => to))
        definition.run_callbacks(:after, self, from, to)
      end
      true
    rescue
      restore_attributes_from(snapshot) if persisted?
      raise
    end

    def transition_to(state, on: nil, **attributes)
      transition_to!(state, on:, **attributes)
    rescue ActiveRecord::RecordInvalid
      false
    end

    def allowed_transitions(on: nil)
      definition = state_machine_definition(on)
      definition.targets_from(self[definition.column])
    end

    def can_transition_to?(state, on: nil) = allowed_transitions(on:).include?(state.to_sym)

    # State predicates (draft?) for string columns are answered here rather than defined up front, so a
    # machine can be declared before its column's enum (as in an admin concern included at the top of the
    # model) without clashing with the predicates the enum defines.
    def method_missing(method_name, *args, &)
      definition = state_predicate_machine(method_name)
      return super unless definition && args.empty?

      self[definition.column].to_s == method_name.to_s.delete_suffix("?")
    end

    def respond_to_missing?(method_name, include_private = false)
      state_predicate_machine(method_name).present? || super
    end

    private

    def state_machine_definition(column)
      definition = column ? self.class.state_machines.fetch(column.to_sym) : self.class.state_machines.values.first
      definition || raise(ArgumentError, "#{self.class.name} has no state machine")
    end

    # A transition can fail before the save (validation) or after it, when an after_transition callback raises
    # and the transaction rolls back. Rails restores neither, and after a save dirty tracking no longer knows
    # the old values. Rebuild each attribute on its database value, then reapply edits made before the call.
    def restore_attributes_from(snapshot)
      snapshot.each do |name, (value, database_value)|
        next if self[name] == value && attribute_in_database(name) == database_value

        write_attribute(name, database_value)
        clear_attribute_changes([name])
        write_attribute(name, value) unless value == database_value
      end
    end

    def state_predicate_machine(method_name)
      return unless method_name.end_with?("?")

      state = method_name.to_s.delete_suffix("?").to_sym
      self.class.state_machines.values.find do |definition|
        !self.class.defined_enums.key?(definition.column.to_s) && definition.states.include?(state)
      end
    end

    def assign_initial_states
      self.class.state_machines.each_value do |definition|
        self[definition.column] = definition.initial if definition.initial && self[definition.column].blank?
      end
    end

    def validate_state_transitions
      self.class.state_machines.each_value do |definition|
        column = definition.column
        next unless will_save_change_to_attribute?(column)

        from = attribute_in_database(column)
        to = self[column]
        if definition.states.exclude?(to&.to_sym)
          errors.add(column, :inclusion, value: to)
        elsif persisted? && !definition.allowed?(from, to)
          errors.add(column, definition.invalid_transition_message(from, to))
        end
      end
    end
  end
end

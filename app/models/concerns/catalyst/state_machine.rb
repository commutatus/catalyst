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
        def action_name(column) = options[:action_name]&.to_s || "#{column}_to_#{to}"

        def bulk_action_name(column) = "bulk_#{action_name(column)}"

        def display_name = options[:display_name] || to.to_s.titleize

        def allow_bulk? = options[:allow_bulk].present?

        def admin? = !options[:background]
      end

      ACTION_OPTIONS = %i[display_name action_name method guard allow_bulk icon_name icon_style display_if
        modal_configuration success_message background].freeze

      attr_reader :model, :column, :initial

      def initialize(model, column, initial:, background: false)
        @model = model
        @column = column.to_sym
        @initial = initial&.to_sym
        @background = background
        @transitions = Hash.new { |hash, key| hash[key] = [] }
        @guards = {}
        @actions = {}
        @callbacks = {before: [], after: []}
      end

      def transition(target, from:, **options, &form_block)
        unknown = options.keys - ACTION_OPTIONS
        raise ArgumentError, "Unknown option(s) #{unknown.to_sentence} for transition on #{model.name}.#{column}" if unknown.any?
        validate_guard!(options[:guard])

        target = target.to_sym
        Array(from).each do |state|
          @transitions[state.to_sym] |= [target]
          @guards[[state.to_sym, target]] = options[:guard] if options.key?(:guard)
        end

        existing = @actions[target]
        @actions[target] = Action.new(target, existing&.options.to_h.merge(options.except(:guard)), form_block || existing&.form_block)
      end

      def before_transition(method_name = nil, from: [], to: [], &)
        add_callback(:before, method_name, from:, to:, after_commit: false, &)
      end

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

      def guard_failure_message(to)
        "can't change to #{to.to_s.humanize.downcase} under the current conditions"
      end

      # The error for a move the record is trying to make, or nil when the move is allowed. A guard failure gets
      # its own message, so it isn't mistaken for a rule violation.
      def transition_error(record, from, to)
        return invalid_transition_message(from, to) unless allowed?(from, to)
        return guard_failure_message(to) unless guard_allows?(record, from, to)

        nil
      end

      def required_fields(to)
        @required_fields ||= {}
        @required_fields.fetch(to.to_sym) do
          @required_fields[to.to_sym] = RequiredFieldRecorder.collect(@actions[to.to_sym]&.form_block)
        end
      end

      def guard_allows?(record, from, to)
        guard = @guards[[from&.to_sym, to.to_sym]]
        guard.nil? || evaluate_guard(record, guard)
      end

      def run_callbacks(kind, record, from, to)
        @callbacks[kind].select { |callback| callback.matches?(from, to) }.each do |callback|
          run = -> { record.instance_exec(from, to, &callback.handler) }
          callback.after_commit ? ActiveRecord.after_all_transactions_commit(&run) : run.call
        end
      end

      private

      def evaluate_guard(record, guard)
        case guard
        when Symbol then record.public_send(guard)
        else guard.call(record)
        end
      end

      def validate_guard!(guard)
        return if guard.nil? || guard.is_a?(Symbol) || guard.respond_to?(:call)

        raise ArgumentError, "guard for #{model.name}.#{column} must be a method name or a lambda"
      end

      def add_callback(kind, method_name, from:, to:, after_commit:, &block)
        raise ArgumentError, "#{kind}_transition needs a method name or a block" unless method_name || block

        handler = block || ->(*) { send(method_name) }
        @callbacks[kind] << Callback.new(Array(from).map(&:to_sym), Array(to).map(&:to_sym), handler, after_commit)
      end
    end

    # Reads which form_field lines of a transition's block are is_required, so the model can require those values for
    # the move from any caller, not only the admin modal. Read on first use, when the database is up, as the block's
    # arguments may query it. Every other call in the block is ignored.
    class RequiredFieldRecorder < BasicObject
      attr_reader :fields

      def self.collect(form_block)
        return [] unless form_block

        recorder = new
        recorder.instance_exec(&form_block)
        recorder.fields
      end

      def initialize
        @fields = []
      end

      def form_field(field_name, options = {}, *)
        @fields << field_name.to_sym if options[:is_required]
      end

      def method_missing(*) = nil

      def respond_to_missing?(*) = true
    end

    # Reads the state_machine lines of a `catalyst do` block as soon as the model calls `catalyst`. The rest of
    # the block is deferred, and skipped in db:/assets: tasks and generators, but the transition rules must
    # exist wherever the model is used: migrations and seeds included. Every other call is ignored here.
    class Collector < BasicObject
      attr_reader :declaration_error

      def self.collect(model, &block)
        collector = new(model)
        collector.instance_eval(&block)
      rescue
        # Other lines can fail here (they run with no DSL behind them) and the block runs again in full later.
        # A broken state_machine line is raised, as db: tasks skip that later run and would lose its rules.
        raise collector.declaration_error if collector.declaration_error

        nil
      end

      def initialize(model)
        @model = model
      end

      def state_machine(...)
        @model.state_machine(...)
      rescue => error
        @declaration_error = error
        ::Kernel.raise
      end

      def method_missing(*) = nil

      def respond_to_missing?(*) = true
    end

    included do
      class_attribute :state_machines, instance_writer: false, default: {}

      # No dependent: option, so a deleted record's history stays, and destroy works before the table exists.
      has_many :state_transitions, as: :transitionable, class_name: "Catalyst::StateTransition"

      before_validation :assign_initial_states, on: :create
      validate :validate_state_transitions
      after_save :record_state_transitions
    end

    class_methods do
      def state_machine(column = :status, initial: nil, background: false, &)
        definition = Definition.new(self, column, initial:, background:)
        definition.instance_eval(&) if block_given?
        reject_clashing_predicates(definition)
        self.state_machines = state_machines.merge(definition.column => definition)
        definition
      end

      # Another state machine library can write its machines into a same-named accessor; only
      # Catalyst::StateMachine::Definition entries drive transitions, filters and the log.
      def state_machine_definitions
        state_machines.values.select { |definition| definition.is_a?(Definition) }
      end

      private

      # String-column predicates are answered by method_missing, so a state whose predicate already exists
      # (valid?, changed?, frozen?) would silently return the existing method's answer.
      def reject_clashing_predicates(definition)
        return if defined_enums.key?(definition.column.to_s)

        clashing = definition.states.select { |state| method_defined?(:"#{state}?") || private_method_defined?(:"#{state}?") }
        return if clashing.empty?

        raise ArgumentError, "#{clashing.to_sentence} on #{name}.#{definition.column} would clash with existing " \
          "#{"method".pluralize(clashing.size)} #{clashing.map { |state| "#{state}?" }.to_sentence}"
      end
    end

    def transition_to!(state, on: nil, **attributes)
      snapshot = attribute_names.to_h { |name| [name, [self[name], attribute_in_database(name)].deep_dup] }
      definition = state_machine_definition(on)
      from = saved_state(definition)&.to_sym
      to = state.to_sym
      reject_transition!(definition, from, to, attributes)

      transaction do
        definition.run_callbacks(:before, self, from, to)
        @transition_attributes = {definition.column => attributes}
        update!(attributes.merge(definition.column => to))
        definition.run_callbacks(:after, self, from, to)
      end
      true
    rescue
      restore_attributes_from(snapshot) if persisted?
      raise
    ensure
      @transition_attributes = nil
    end

    def transition_to(state, on: nil, **attributes)
      transition_to!(state, on:, **attributes)
    rescue ActiveRecord::RecordInvalid
      false
    end

    def allowed_transitions(on: nil)
      definition = state_machine_definition(on)
      definition.targets_from(saved_state(definition))
    end

    def transitioned_at(state, on: nil) = last_transition_to(state, on:)&.created_at

    def transitioned_by(state, on: nil) = last_transition_to(state, on:)&.transitioned_by

    def can_transition_to?(state, on: nil)
      definition = state_machine_definition(on)
      from = saved_state(definition)
      definition.targets_from(from).include?(state.to_sym) && definition.guard_allows?(self, from, state.to_sym)
    end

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
      definitions = self.class.state_machine_definitions
      definition = column ? definitions.find { |entry| entry.column == column.to_sym } : definitions.first
      definition || raise(ArgumentError, "#{self.class.name} has no state machine")
    end

    # Checked before any callback runs, so a move the rules, a guard or a blank required field refuse never fires
    # before_transition side effects (an API call, a job) that the rollback can't undo. update! checks again, in
    # validate_state_transitions.
    def reject_transition!(definition, from, to, attributes)
      return unless persisted?

      errors.clear
      if (message = definition.transition_error(self, from, to))
        errors.add(definition.column, message)
      else
        missing_required_fields(definition, to, attributes).each { |field| errors.add(field, :blank) }
      end
      raise ActiveRecord::RecordInvalid, self if errors.any?
    end

    def missing_required_fields(definition, to, attributes = {})
      # A form field needn't be a model attribute (action forms post plain params), so a field the
      # record can't read can't be checked here — the modal still enforces its is_required.
      definition.required_fields(to).select do |field|
        next false unless attributes.key?(field) || respond_to?(field)

        (attributes.key?(field) ? attributes[field] : public_send(field)).blank?
      end
    end

    # Rails restores no attributes on rollback, and once update! has saved, dirty tracking no longer knows the
    # old values, so each attribute is rebuilt on its database value with earlier unsaved edits reapplied.
    def restore_attributes_from(snapshot)
      snapshot.each do |name, (value, database_value)|
        next if self[name] == value && attribute_in_database(name) == database_value

        write_attribute(name, database_value)
        clear_attribute_changes([name])
        write_attribute(name, value) unless value == database_value
      end
    end

    # Moves are checked from the saved state, as validate_state_transitions does, so an unsaved change to the
    # column doesn't change which moves are allowed or which callbacks run.
    def saved_state(definition)
      persisted? ? attribute_in_database(definition.column) : self[definition.column]
    end

    def last_transition_to(state, on:)
      return unless state_transitions_table?

      column = state_machine_definition(on).column
      state_transitions.on_column(column).where(to_state: state.to_s).chronological.last
    end

    # Written in the save's transaction, so a move that rolls back leaves no row. Logging starts once the host
    # app has run `rails g catalyst:add_state_transitions`.
    def record_state_transitions
      return unless state_transitions_table?

      self.class.state_machine_definitions.each do |definition|
        next unless saved_change_to_attribute?(definition.column)

        from, to = saved_change_to_attribute(definition.column)
        state_transitions.create!(
          state_column: definition.column, from_state: from, to_state: to, transitioned_by: transition_actor,
          metadata: transition_metadata(@transition_attributes.to_h.fetch(definition.column, {}))
        )
      end
    end

    def state_transitions_table? = Catalyst::StateTransition.table_exists?

    def transition_actor
      user = ::Current.user if defined?(::Current) && ::Current.respond_to?(:user)
      user if user.is_a?(ActiveRecord::Base) && user.persisted?
    end

    # The values passed to transition_to! with the move (the transition's form fields, for an admin action).
    # Plain saves pass none. Blank fields and uploads are left out: neither belongs in a log row.
    def transition_metadata(attributes)
      attributes.compact_blank.reject { |_name, value| value.respond_to?(:read) }.as_json
    end

    def state_predicate_machine(method_name)
      return unless method_name.end_with?("?")

      state = method_name.to_s.delete_suffix("?").to_sym
      self.class.state_machine_definitions.find do |definition|
        !self.class.defined_enums.key?(definition.column.to_s) && definition.states.include?(state)
      end
    end

    def assign_initial_states
      self.class.state_machine_definitions.each do |definition|
        self[definition.column] = definition.initial if definition.initial && self[definition.column].blank?
      end
    end

    def validate_state_transitions
      self.class.state_machine_definitions.each do |definition|
        column = definition.column
        next unless will_save_change_to_attribute?(column)

        from = attribute_in_database(column)
        to = self[column]
        if definition.states.exclude?(to&.to_sym)
          errors.add(column, :inclusion, value: to)
        elsif persisted? && (message = definition.transition_error(self, from, to))
          errors.add(column, message)
        elsif persisted?
          # A field the model already validates for presence is reported by that validation, not twice.
          missing_required_fields(definition, to)
            .reject { |field| self.class.validators_on(field).any? { |validator| validator.kind == :presence } }
            .each { |field| errors.add(field, :blank) }
        end
      end
    end
  end
end

module Catalyst
  module Models
    module StateMachineDsl
      DEFAULT_TRANSITION_ICON = "fa-solid fa-arrow-right".freeze

      # Catalyst::StateMachine::Collector registers the machine when `catalyst` is called, so this only
      # registers it if that early pass couldn't.
      def state_machine(column = :status, **options, &)
        return if ar_model.try(:state_machines)&.[](column.to_sym).is_a?(Catalyst::StateMachine::Definition)

        ar_model.state_machine(column, **options, &)
      end

      def state_machine_states(column)
        admin_state_machines.find { |definition| definition.column.to_s == column.to_s }&.states
      end

      private

      # A model using another state machine library (e.g. state_machines) also answers state_machines
      # with entries that aren't Catalyst definitions.
      def admin_state_machines
        (ar_model.try(:state_machines) || {}).values.select do |definition|
          definition.is_a?(Catalyst::StateMachine::Definition) && definition.admin?
        end
      end

      def build_state_machines
        index_action = find_action(:index)
        return unless index_action

        admin_state_machines.each do |definition|
          transitions = definition.admin_actions
          transition_group(definition) do
            transitions.each { |transition| on_index(index_action) { define_transition_action(definition, transition) } }
          end
          transitions.select(&:allow_bulk?).each do |transition|
            on_index(index_action) { define_bulk_transition_action(definition, transition) }
          end
          on_index(index_action) { add_state_filter(index_action, definition) }
        end
      ensure
        @current_action = nil
      end

      def transition_group(definition, &)
        return yield if definition.admin_actions.size < 2

        action_group("Transition: #{definition.column.to_s.humanize}", icon_name: DEFAULT_TRANSITION_ICON, &)
      end

      # Defining an action moves @current_action (a bulk action's form leaves it unset), so each one starts
      # again from index.
      def on_index(index_action)
        @current_action = index_action
        yield
      end

      def define_transition_action(definition, transition)
        check_transition_method!(transition)
        action_name = transition.action_name(definition.column)
        column = definition.column
        user_display_if = transition.options[:display_if]

        custom_action(
          name: action_name, path: ":id/#{action_name}", route_type: "member", verb: :patch,
          display_if: lambda { |record|
            record.can_transition_to?(transition.to, on: column) && (user_display_if.nil? || user_display_if.call(record))
          },
          success_message: transition.options[:success_message] || transition_success_message(transition),
          error_message: transition_error_message(transition),
          **transition_action_options(transition)
        ) do
          # A :modal action's block is the submit code itself; on_submit only exists for form modals.
          if transition.form_block
            transition_form(transition)
            on_submit { transitioned_record(definition, transition, params[:id], action_name) }
          else
            transitioned_record(definition, transition, params[:id], action_name)
          end
        end
      end

      # Returns the record with its errors rather than raising, so custom_action passes error_message the
      # record and its errors. Bulk actions need the raise: it is how they mark a record as failed.
      def transitioned_record(...)
        perform_state_transition(...)
      rescue ActiveRecord::RecordInvalid => error
        error.record
      end

      def define_bulk_transition_action(definition, transition)
        action_name = transition.bulk_action_name(definition.column)

        bulk_action(name: action_name, **transition_action_options(transition, bulk: true)) do |id|
          if transition.form_block
            transition_form(transition)
            on_submit { |id| perform_state_transition(definition, transition, id, action_name) }
          else
            perform_state_transition(definition, transition, id, action_name)
          end
        end
      end

      def transition_action_options(transition, bulk: false)
        label = bulk ? "Bulk Transition: #{transition.display_name}" : transition.display_name
        modal_configuration = {title: label, confirmation_text: label}
        modal_configuration[:description] = transition_description(transition, bulk:) unless transition.form_block
        {
          display_name: label, display_type: transition.form_block ? :form_modal : :modal,
          icon_name: transition.options[:icon_name] || DEFAULT_TRANSITION_ICON, icon_style: transition.options[:icon_style],
          modal_configuration: modal_configuration.merge(transition.options[:modal_configuration].to_h)
        }
      end

      def transition_description(transition, bulk:)
        model_label = ar_model.model_name.human.downcase
        subject = bulk ? "the selected #{model_label.pluralize}" : "this #{model_label}"
        "You're moving #{subject} to #{transition.to.to_s.humanize}."
      end

      def transition_form(transition)
        form_block = transition.form_block
        form do
          section("") { instance_exec(&form_block) if form_block }
        end
      end

      def transition_success_message(transition)
        model_label = ar_model.model_name.human
        ->(_record) { {header: "#{model_label} moved to #{transition.to.to_s.humanize.downcase}."} }
      end

      def transition_error_message(transition)
        model_label = ar_model.model_name.human
        target = transition.to.to_s.humanize.downcase
        ->(_record, errors) { {header: "#{model_label} couldn't be moved to #{target}", body: ERB::Util.html_escape(errors.full_messages.to_sentence)} }
      end

      def perform_state_transition(definition, transition, id, action_name)
        record = Catalyst::Authorization.find_record(Catalyst::Authorization.policy_scope(name, action_name), id)
        column = definition.column
        display_if = transition.options[:display_if]
        unless display_if.nil? || display_if.call(record)
          record.errors.add(column, definition.guard_failure_message(transition.to))
          raise ActiveRecord::RecordInvalid, record
        end
        unless record.can_transition_to?(transition.to, on: column)
          record.errors.add(column, definition.transition_error(record, record[column], transition.to) ||
            definition.invalid_transition_message(record[column], transition.to))
          raise ActiveRecord::RecordInvalid, record
        end

        values = transition_form_values(action_name, record)
        method_name = transition.options[:method]
        method_name ? run_transition_method(record, method_name, values) : record.transition_to!(transition.to, on: column, **values)
        record
      end

      # Form values go in as keywords only: passed positionally, reordering the form_field lines would silently
      # swap the arguments, while a keyword that doesn't match a field fails loudly.
      def check_transition_method!(transition)
        method_name = transition.options[:method]
        return unless method_name && transition.form_block && ar_model.method_defined?(method_name)
        return if takes_keywords?(ar_model.instance_method(method_name))

        raise ArgumentError, "#{ar_model.name}##{method_name} must take the form fields of the " \
          "#{transition.display_name.inspect} transition as keyword arguments"
      end

      def run_transition_method(record, method_name, values)
        return record.public_send(method_name) if values.empty?
        return record.public_send(method_name, **values) if takes_keywords?(record.method(method_name))

        raise ArgumentError, "#{record.class.name}##{method_name} must take the form fields as keyword arguments " \
          "(#{values.keys.map { |key| "#{key}:" }.join(", ")})"
      end

      def takes_keywords?(method) = method.parameters.map(&:first).intersect?(%i[key keyreq keyrest])

      def transition_form_values(action_name, record)
        form_params = params.fetch(ar_model.model_name.param_key, {})
        definition = Catalyst::FormDefinition.new(ar_model, @available_fields[action_name.to_sym], include_partials: true)
        field_names = definition.resolved_definitions(record, nil, form_params, visible_only: false)
          .flat_map(&:entries).map(&:name).uniq
        return {} if field_names.empty?

        # Every declared field is passed, blank or not, so method: methods always get the same keywords and the
        # model's own validations report missing values.
        submitted = form_params.permit(*field_names)
        field_names.to_h { |field_name| [field_name.to_sym, submitted[field_name]] }
      end

      def add_state_filter(index_action, definition)
        return if Array(index_action.filters).any? { |filter| filter.db_column_name.to_s == definition.column.to_s }

        filter(definition.column, :multi_select)
      end
    end
  end
end

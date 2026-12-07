module Catalyst
  module Models
    module StateMachineDsl
      DEFAULT_TRANSITION_ICON = "fa-solid fa-arrow-right".freeze

      # Catalyst::StateMachine::Collector registers the machine when `catalyst` is called, so this only
      # registers it if that early pass couldn't.
      def state_machine(column = :status, **options, &)
        return if ar_model.try(:state_machines)&.key?(column.to_sym)

        ar_model.state_machine(column, **options, &)
      end

      def state_machine_states(column)
        admin_state_machines.find { |definition| definition.column.to_s == column.to_s }&.states
      end

      private

      def admin_state_machines
        (ar_model.try(:state_machines) || {}).values.select(&:admin?)
      end

      def build_state_machines
        index_action = find_action(:index)
        return unless index_action

        admin_state_machines.each do |definition|
          definition.admin_actions.each do |transition|
            on_index(index_action) { define_transition_action(definition, transition) }
            on_index(index_action) { define_bulk_transition_action(definition, transition) } if transition.allow_bulk?
          end
          on_index(index_action) { add_state_filter(index_action, definition) }
        end
      ensure
        @current_action = nil
      end

      # Defining an action moves @current_action (a bulk action's form leaves it unset), so each one starts
      # again from index.
      def on_index(index_action)
        @current_action = index_action
        yield
      end

      def define_transition_action(definition, transition)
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
        label = transition_label(transition, bulk:)
        {
          display_name: label, display_type: transition.form_block ? :form_modal : :modal,
          icon_name: transition.options[:icon_name] || DEFAULT_TRANSITION_ICON, icon_style: transition.options[:icon_style],
          modal_configuration: {title: label, confirmation_text: label}
              .merge(transition.options[:modal_configuration].to_h)
        }
      end

      def transition_label(transition, bulk:)
        prefix = bulk ? "Bulk Transition: " : "Transition: "
        "#{prefix}#{transition.display_name}"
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
        ->(_record, errors) { {header: "#{model_label} couldn't be moved to #{target}", body: errors.full_messages.to_sentence} }
      end

      def perform_state_transition(definition, transition, id, action_name)
        record = Catalyst::Authorization.find_record(Catalyst::Authorization.policy_scope(name, action_name), id)
        column = definition.column
        unless record.can_transition_to?(transition.to, on: column)
          record.errors.add(column, definition.transition_error(record, record[column], transition.to) ||
            definition.invalid_transition_message(record[column], transition.to))
          raise ActiveRecord::RecordInvalid, record
        end

        values = transition_form_values(action_name)
        method_name = transition.options[:method]
        method_name ? run_transition_method(record, method_name, values) : record.transition_to!(transition.to, on: column, **values)
        record
      end

      def run_transition_method(record, method_name, values)
        parameter_types = record.method(method_name).parameters.map(&:first)
        if parameter_types.intersect?(%i[key keyreq keyrest])
          record.public_send(method_name, **values)
        elsif parameter_types.intersect?(%i[req opt rest])
          record.public_send(method_name, *values.values)
        else
          record.public_send(method_name)
        end
      end

      def transition_form_values(action_name)
        field_names = Array(@available_fields[action_name.to_sym]).flat_map do |section|
          section.section_fields.filter_map { |entry| entry[:object].try(:field_name) }
        end
        return {} if field_names.empty?

        # Every declared field is passed, blank or not, so positional method: methods always get the same arity
        # and the model's own validations report missing values.
        submitted = params.fetch(ar_model.model_name.param_key, {}).permit(*field_names)
        field_names.to_h { |field_name| [field_name.to_sym, submitted[field_name]] }
      end

      def add_state_filter(index_action, definition)
        return if Array(index_action.filters).any? { |filter| filter.db_column_name.to_s == definition.column.to_s }

        filter(definition.column, :multi_select)
      end
    end
  end
end

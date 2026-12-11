module Catalyst
  module Extensions
    module Kinds
      # A member action on a record, shown with the model's other custom actions:
      #   mode "form"       - a modal form with a subset of the edit form's fields
      #   mode "set_values" - a confirmed button that writes fixed values to edit-form fields
      class CustomAction < Base
        MODES = %w[form set_values].freeze
        MAX_FIELDS = 20

        permission :edit
        describe "A record action next to Edit: a smaller form, or a button that sets fixed values.",
          mode: "form | set_values (default form)",
          fields: "form: edit-form field names to show, e.g. [\"full_name\"]",
          values: "set_values: {field => value}, fields from the edit form, e.g. {\"status\": \"archived\"}",
          confirm: "set_values: confirmation text shown before running",
          condition: "optional {column => value or [values]}: show only for matching records",
          success_message: "optional text shown after it succeeds",
          icon: "optional Font Awesome class, e.g. \"fa-solid fa-user-pen\""

        def build
          action = Catalyst::Models::CustomAction.new(
            **action_attributes(member: true), action_type: :custom, route_type: :member, verb: :patch, parent: "show",
            show_on_index: true, display_if: condition_block, success_message: message_block(settings[:success_message]),
            **display_attributes
          )
          action.code_block = submit_block
          built(action, form? ? [form_section(action)] : nil)
        end

        private

        def mode = settings[:mode].presence || "form"

        def form? = mode == "form"

        def chosen_fields = Array(settings[:fields]).map(&:to_s)

        def validate
          return error("mode must be one of #{MODES.to_sentence}") unless MODES.include?(mode)
          return error("#{ct_model.name} has no edit action") unless code_action(:edit)

          form? ? validate_fields : validate_values
          validate_condition
          validate_text(:confirm)
          validate_text(:success_message)
        end

        def validate_fields
          fields = chosen_fields
          return error("fields must list between 1 and #{MAX_FIELDS} edit-form fields") unless fields.size.between?(1, MAX_FIELDS)
          return error("fields must not repeat") unless fields.uniq.size == fields.size

          unknown = fields - allowed_fields.keys
          return if unknown.empty?

          error("#{unknown.to_sentence} #{(unknown.size == 1) ? "is" : "are"} not on the #{ct_model.name} edit form " \
            "(allowed: #{allowed_fields.keys.to_sentence})")
        end

        def display_attributes
          if form?
            {display_type: :form_modal, modal_configuration: {title: label, confirmation_text: "Save"}}
          else
            {display_type: :modal, modal_configuration: confirm_modal}
          end
        end

        def form_section(action)
          section = Catalyst::Models::Section.new("", action, ct_model, nil, nil, nil)
          chosen_fields.each { |name| section.section_fields << {type: :field, object: allowed_fields[name]} }
          section
        end

        # Runs in the request: the record is found inside the permission scope of "edit", only the listed fields are
        # permitted, and the save is checked against the scope in the same transaction, exactly like the edit form.
        def submit_block
          values = (fixed_values unless form?)
          permit_list = (FieldAllowlist.permit_list(chosen_fields.map { |name| allowed_fields[name] }) if form?)
          param_key = ar_model.model_name.param_key
          lambda do |_response_object|
            params = ct_model.params
            scope = policy_scope
            record = Catalyst::Authorization.find_record(scope, params[:id])
            record.assign_attributes(values || params.fetch(param_key, {}).permit(*permit_list))
            Catalyst::Authorization.save_within_scope(record, scope)
            record
          end
        end
      end
    end
  end
end

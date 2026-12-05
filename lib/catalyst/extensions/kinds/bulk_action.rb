module Catalyst
  module Extensions
    module Kinds
      # A bulk action on the index: writes fixed values to the selected records' edit-form fields.
      class BulkAction < Base
        permission :edit
        describe "An index bulk action that sets fixed values on the selected records.",
          values: "{field => value}, fields from the edit form, e.g. {\"status\": \"archived\"}",
          confirm: "optional confirmation text",
          success_message: "optional text shown after it succeeds",
          icon: "optional Font Awesome class"

        def build
          action = Catalyst::Models::BulkAction.new(
            name: action_name, display_name: extension.label, model_name: ct_model.name, action_type: :bulk_action,
            verb: :post, path: path(member: false), icon_name:, execution_mode: :individual,
            display_type: :modal, modal_configuration: {title: extension.label, description: settings[:confirm].presence || "Are you sure?",
                                                        confirmation_text: "Confirm"},
            success_message: message_block(settings[:success_message]), error_message: ->(*) {}
          )
          action.code_block = update_block(settings[:values].to_h.transform_keys(&:to_s))
          Catalyst::Extension::Built.new(mark(action), nil)
        end

        private

        def validate
          return error("#{ct_model.name} has no edit action") unless code_action(:edit)

          validate_values(settings[:values], FieldAllowlist.form_fields(ct_model))
          text_setting(:confirm)
          text_setting(:success_message)
        end

        # Ids are checked against the scope before the block runs (Catalyst::Actions::Bulk); the lookup here is scoped
        # again so a record that left the scope meanwhile fails instead of being written.
        def update_block(values)
          ct_model = self.ct_model
          action_name = self.action_name
          lambda do |id|
            scope = Catalyst::Authorization.policy_scope(ct_model.name, action_name, ct_model.ar_model)
            record = scope.find(id)
            record.assign_attributes(values)
            Catalyst::Authorization.save_within_scope(record, scope) || raise(ActiveRecord::RecordInvalid, record)
          end
        end
      end
    end
  end
end

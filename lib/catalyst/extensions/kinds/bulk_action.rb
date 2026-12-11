module Catalyst
  module Extensions
    module Kinds
      class BulkAction < Base
        permission :edit
        describe "An index bulk action that sets fixed values on the selected records.",
          values: "{field => value}, fields from the edit form, e.g. {\"status\": \"archived\"}",
          confirm: "optional confirmation text",
          success_message: "optional text shown after it succeeds",
          icon: "optional Font Awesome class"

        def build
          action = Catalyst::Models::BulkAction.new(
            **action_attributes(member: false), action_type: :bulk_action, verb: :post, execution_mode: :individual,
            display_type: :modal, modal_configuration: confirm_modal,
            success_message: message_block(settings[:success_message]), error_message: ->(*) {}
          )
          action.code_block = update_block
          built(action)
        end

        private

        def validate
          return error("#{ct_model.name} has no edit action") unless code_action(:edit)

          validate_values
          validate_text(:confirm)
          validate_text(:success_message)
        end

        # Ids are checked against the scope before the block runs (Catalyst::Actions::Bulk); the lookup here is scoped
        # again so a record that left the scope meanwhile fails instead of being written.
        def update_block
          values = fixed_values
          lambda do |id|
            scope = policy_scope
            record = scope.find(id)
            record.assign_attributes(values)
            Catalyst::Authorization.save_within_scope(record, scope) || raise(ActiveRecord::RecordInvalid, record)
          end
        end
      end
    end
  end
end

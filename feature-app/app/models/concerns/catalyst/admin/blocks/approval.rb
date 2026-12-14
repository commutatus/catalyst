module Catalyst
  module Admin::Blocks
    module Approval
      ACTIONS = proc do |reject_if: ->(record) { record.pending? }|
        model_class = ar_model
        param_key = model_class.model_name.param_key

        custom_action name: "approve", route_type: "member", verb: "patch", path: ":id/approve",
          display_type: :form_modal, icon_name: "fa-regular fa-circle-check",
          modal_configuration: {title: "Approve", confirmation_text: "Approve"},
          display_if: ->(record) { record.pending? } do
          form do
            section "" do
              form_field :approval_comment, input_type: :text
            end
          end
          on_submit do
            record = model_class.find(params[:id])
            record.approve(params.dig(param_key, :approval_comment))
            record
          end
        end

        custom_action name: "reject", route_type: "member", verb: "patch", path: ":id/reject",
          display_type: :form_modal, icon_name: "fa-regular fa-ban",
          modal_configuration: {title: "Reject", confirmation_text: "Reject"},
          display_if: reject_if do
          form do
            section "" do
              form_field :rejection_comment, input_type: :text
            end
          end
          on_submit do
            record = model_class.find(params[:id])
            record.reject(params.dig(param_key, :rejection_comment))
            record
          end
        end
      end
    end
  end
end

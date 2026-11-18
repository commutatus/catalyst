# Shared cm_admin DSL blocks, reused across models with `use_block`.

CmAdmin.define_block :approval_actions do |reject_if: ->(record) { record.pending? }|
  model_class = ar_model
  param_key = model_class.model_name.param_key

  custom_action name: "approve", route_type: "member", verb: "patch", path: ":id/approve",
    display_type: :form_modal, icon_name: "fa-regular fa-circle-check",
    modal_configuration: {title: "Approve", confirmation_text: "Approve"},
    display_if: ->(record) { record.pending? } do
    form do
      cm_section "" do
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
      cm_section "" do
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

CmAdmin.define_block :status_change_log do
  statuses = ar_model.statuses.keys
  cm_section "Status Change Log" do
    statuses.each do |status|
      field "#{status}_by_name", label: "#{status.capitalize} By",
        display_if: ->(record) { record.public_send(:"#{status}_by_name").present? }
      field "#{status}_at", field_type: :date, format: "%d %b, %Y",
        display_if: ->(record) { record.public_send(:"#{status}_at").present? }
    end
    field :approval_comment, display_if: ->(record) { record.approval_comment.present? }
    field :rejection_comment, display_if: ->(record) { record.rejection_comment.present? }
  end
end

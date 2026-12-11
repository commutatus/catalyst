module Catalyst
  module Admin::Blocks
    module StatusChangeLog
      SECTION = proc do
        statuses = ar_model.statuses.keys
        section "Status Change Log" do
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
    end
  end
end

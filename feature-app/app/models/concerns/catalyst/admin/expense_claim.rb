module Catalyst
  module Admin::ExpenseClaim
    extend ActiveSupport::Concern

    STATUS_TAG_CLASS = {
      draft: "ct-badge-gray", submitted: "ct-badge-blue", approved: "ct-badge-green", rejected: "ct-badge-red",
      reimbursed: "ct-badge-purple"
    }.freeze
    PAYMENT_STATE_TAG_CLASS = {unpaid: "ct-badge-gray", scheduled: "ct-badge-yellow", paid: "ct-badge-green"}.freeze

    included do
      catalyst do
        actions
        icon_name "fa-solid fa-receipt"

        state_machine :status, initial: :draft do
          transition :submitted, from: :draft, display_name: "Submit", call: :submit, allow_bulk: true
          transition :approved, from: :submitted, display_name: "Approve", icon_name: "fa-solid fa-check", allow_bulk: true
          transition :rejected, from: :submitted, display_name: "Reject", icon_name: "fa-solid fa-xmark", call: :reject,
            error_message: ->(_claim, errors) { {header: "Couldn't reject the claim", body: errors.full_messages.to_sentence} } do
            form_field :rejection_comment, input_type: :text, is_required: true
          end
          transition :draft, from: :submitted, display_name: "Request changes", call: :request_changes do
            form_field :revision_comment, input_type: :text, is_required: true
          end
          transition :reimbursed, from: :approved, display_name: "Mark reimbursed"

          after_transition to: :submitted do
            update_column(:submitted_at, Time.current)
          end
        end

        state_machine :payment_state, initial: :unpaid do
          transition :scheduled, from: :unpaid, display_name: "Schedule payment", display_if: lambda(&:approved?)
          transition :paid, from: :scheduled, display_name: "Mark paid"
          transition :unpaid, from: :scheduled, display_name: "Cancel payment"
        end

        index do
          page_title "Expense Claims"
          filter %i[title], :search, placeholder: "Search"
          column :title
          column :amount
          column :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
          column :payment_state, field_type: :badge, badge_class: PAYMENT_STATE_TAG_CLASS
          column :created_at, field_type: :date, format: "%d %b, %Y"
        end

        show page_title: :title do
          tab :details, "" do
            section "Claim details" do
              field :title
              field :amount
              field :status, field_type: :badge, badge_class: STATUS_TAG_CLASS
              field :payment_state, field_type: :badge, badge_class: PAYMENT_STATE_TAG_CLASS
              field :submitted_at, field_type: :date, format: "%d %b, %Y", display_if: ->(claim) { claim.submitted_at.present? }
              field :rejection_comment, display_if: ->(claim) { claim.rejection_comment.present? }
              field :revision_comment, display_if: ->(claim) { claim.revision_comment.present? }
            end
          end
        end

        new page_title: "Add Expense Claim" do
          section "Details" do
            form_field :title
            form_field :amount, input_type: :decimal
          end
        end

        edit page_title: "Edit Expense Claim" do
          section "Details" do
            form_field :title
            form_field :amount, input_type: :decimal
          end
        end
      end
    end
  end
end

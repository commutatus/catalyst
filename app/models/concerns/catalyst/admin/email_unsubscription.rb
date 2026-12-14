module Catalyst
  module Admin::EmailUnsubscription
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {unsubscribed: "ct-badge-red", resubscribed: "ct-badge-green"}.freeze

    included do
      catalyst do
        actions only: %i[index show]
        display_name "Email Unsubscriptions"
        icon_name "fa-solid fa-bell-slash"

        index page_title: "Email Unsubscriptions" do
          filter :search_across, :search, filter_with: :search_across, placeholder: "Search by email"
          filter :email_purpose, :multi_select, placeholder: "Purpose", helper_method: :ct_email_purpose_options
          filter :status, :multi_select, placeholder: "Status"
          filter :unsubscribed_at, :date, placeholder: "Unsubscribed At"

          column :id
          column :email, copyable: true
          column :purpose_label, header: "Purpose"
          column :status, field_type: :badge, badge_class: Catalyst::Admin::EmailUnsubscription::STATUS_TAG_COLOR
          column :unsubscribed_at, field_type: :datetime
          column :resubscribed_at, field_type: :datetime
        end

        show page_title: :ct_display_name do
          tab :profile, "" do
            custom_action name: "resubscribe", display_name: "Resubscribe", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-bell", path: ":id/resubscribe", display_type: :modal,
              display_if: lambda(&:unsubscribed?),
              modal_configuration: {title: "Resubscribe", confirmation_text: "Resubscribe"} do
              unsubscription = ::Catalyst::EmailUnsubscription.find(params[:id])
              unsubscription.resubscribe!(by: ::Current.user)
              unsubscription
            end
            @action.alert_box body: "This address will start receiving these emails again. Only resubscribe someone who asked for it.",
              type: :warning

            section "Details" do
              field :id
              field :email, field_type: :link_to_email
              field :email_purpose, label: "Purpose"
              field :purpose_label, label: "Purpose Label"
              field :status, field_type: :badge, badge_class: Catalyst::Admin::EmailUnsubscription::STATUS_TAG_COLOR
              field :unsubscribed_at, field_type: :datetime
              field :resubscribed_at, field_type: :datetime, display_if: ->(record) { record.resubscribed_at.present? }
              field :resubscribed_by_id, label: "Resubscribed By User ID", display_if: ->(record) { record.resubscribed_by_id.present? }
              field :ct_email_log_id, label: "Unsubscribed From Email Log ID", display_if: ->(record) { record.ct_email_log_id.present? }
            end
          end
        end
      end
    end
  end
end

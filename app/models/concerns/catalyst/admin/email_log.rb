module Catalyst
  module Admin::EmailLog
    extend ActiveSupport::Concern

    OVERALL_STATUS_TAG_COLOR = {
      processing: "ct-badge-blue",
      success: "ct-badge-green",
      failed: "ct-badge-red",
      partial_success: "ct-badge-orange",
      skipped: "ct-badge-gray"
    }.freeze

    RECIPIENT_STATUS_TAG_COLOR = {
      processed: "ct-badge-yellow",
      delivered: "ct-badge-green",
      opened: "ct-badge-blue",
      clicked: "ct-badge-purple",
      failed: "ct-badge-red",
      hard_bounce: "ct-badge-red",
      inactive_recipient: "ct-badge-red",
      undeliverable: "ct-badge-red",
      unsubscribed: "ct-badge-gray"
    }.freeze

    included do
      catalyst do
        actions only: %i[index show]
        display_name "Email Logs"
        icon_name "fa-solid fa-envelope-circle-check"

        index do
          eager_load_associations [:record]

          filter :search_across, :search, filter_with: :search_across,
            placeholder: "Search by ID, Message ID, Subject, Record ID, Failure Reason"
          filter :status, :multi_select, placeholder: "Status"
          filter :created_at, :date, placeholder: "Created At"
          filter :module_name, :multi_select, placeholder: "Module", display_name: "Module",
            helper_method: :ct_email_log_module_options
          filter :triggered_by_type, :multi_select, placeholder: "Triggered By", display_name: "Triggered By"
          filter :email_purpose, :multi_select, placeholder: "Purpose", display_name: "Purpose", helper_method: :ct_email_log_purpose_options
          filter :from_email, :multi_select, placeholder: "Sender", display_name: "Sender",
            helper_method: :ct_email_log_sender_options
          filter :to, :multi_select, filter_with: :filter_by_to_email, placeholder: "Recipient Email", display_name: "Recipient Email",
            helper_method: :ct_email_log_recipient_options

          column :id
          column :message_id_display, header: "Message ID", copyable: true
          column :subject
          column :to, header: "Recipient"
          column :status, field_type: :badge, badge_class: OVERALL_STATUS_TAG_COLOR
          column :created_at, field_type: :datetime, format: "%I:%M:%S %p, %d %b, %Y"
          column :module_name, field_type: :custom, helper_method: :ct_email_log_module_name_display, header: "Module"
          column :record_url, field_type: :custom, helper_method: :ct_email_log_record_display, header: "Record"
          column :from_email, header: "Sender", copyable: true
          column :triggered_by_type_display, header: "Triggered By"
          column :failure_reason
        end

        show page_title: :ct_display_name do
          tab :profile, "" do
            show_section "General Information" do
              field :id
              field :message_id_display, label: "Message ID", copyable: true
              field :subject
              field :status, field_type: :badge, badge_class: OVERALL_STATUS_TAG_COLOR
              field :created_at, field_type: :datetime, format: "%I:%M:%S %p, %d %b, %Y"
              field :module_name, label: "Module", display_if: ->(record) { record.module_name.present? }
              field :record_url, field_type: :link, label: "Record", link_text: :ct_email_log_record_link_text, display_if: lambda { |record|
                record.record_url.present?
              }
              field :triggered_by_type_display, label: "Triggered By"
              field :purpose_display, label: "Purpose"
              field :triggered_by_id, label: "Triggered By User ID", display_if: ->(record) { record.triggered_by_id.present? }
            end

            show_section "Recipients" do
              nested_form_field :recipients_with_engagement do
                field :email, field_type: :link_to_email
                field :recipient_type, field_type: :string
                field :status, field_type: :badge, badge_class: RECIPIENT_STATUS_TAG_COLOR
                field :processed_at, field_type: :custom, helper_method: :format_recipient_date
                field :delivered_at, field_type: :custom, helper_method: :format_recipient_date
                field :first_opened_at, field_type: :custom, helper_method: :format_recipient_date
                field :last_opened_at, field_type: :custom, helper_method: :format_recipient_date
                field :failed_at, field_type: :custom, helper_method: :format_recipient_date
                field :total_opens, label: "Total Opens"
                field :link_clicks, label: "Link Clicks"
              end
            end

            show_section "Click Details", display_if: ->(record) { record.click_details.present? } do
              nested_form_field :click_details do
                field :link, label: "Link", field_type: :link
                field :link_clicks, label: "Link Clicks"
                field :click_rate, label: "Click Rate"
              end
            end

            show_section "Sender Information", display_if: lambda { |record|
              record.from_email.present? || record.from_name.present? || record.reply_to.present?
            } do
              field :from_email, label: "From Email", display_if: ->(record) { record.from_email.present? }, field_type: :link_to_email
              field :from_name, label: "From Name", display_if: ->(record) { record.from_name.present? }
              field :reply_to, label: "Reply To", display_if: ->(record) { record.reply_to.present? }
            end

            show_section "Failure Information", display_if: ->(record) { record.failed? } do
              field :failed_at, field_type: :datetime, format: "%I:%M:%S %p, %d %b, %Y"
              field :failure_reason
              field :error_code
              field :raw_error_response
            end

            show_section "Technical Details", display_if: lambda { |record|
              record.template_name.present? || record.partial_file_path.present? || record.in_reply_to.present? || record.references.present? || record.delivery_method_options.present? || record.attachment_metadata.present?
            } do
              field :template_name, label: "Template", display_if: ->(record) { record.template_name.present? }
              field :partial_file_path, display_if: ->(record) { record.partial_file_path.present? }
              field :in_reply_to, display_if: ->(record) { record.in_reply_to.present? }
              field :references, display_if: ->(record) { record.references.present? }
              field :delivery_method_options, display_if: ->(record) { record.delivery_method_options.present? }
              field :attachment_metadata, display_if: ->(record) { record.attachment_metadata.present? }
            end
          end
        end

        tab :events, "ct_webhook_events", associated_model: :ct_webhook_events,
          layout_type: "ct_association_index", associated_model_name: "Catalyst::WebhookEvent",
          eager_load_associations: [:recipient] do
          column :id
          column :recipient, header: "Recipient", field_type: :custom, helper_method: :format_event_recipient
          column :event_type, header: "Event Type"
          column :created_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
          column :processed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
          column :error_message, field_type: :custom, helper_method: :format_event_error_message
        end
      end
    end
  end
end

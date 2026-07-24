module CmAdmin
  module CmWebhookLog
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {
      received: 'cm-badge-blue',
      processed: 'cm-badge-green',
      failed: 'cm-badge-red'
    }.freeze

    included do
      cm_admin do
        actions only: %i[index show]
        set_display_name 'Webhook Logs'
        set_icon 'fa-solid fa-webhook'

        cm_index do
          filter :search_across, :search, filter_with: :search_across,
                                          placeholder: 'Search by ID, Source, Event Type, External ID, Error'
          filter :status, :multi_select, placeholder: 'Status'
          filter :source, :multi_select, placeholder: 'Source', display_name: 'Source',
                                         helper_method: :cm_webhook_log_source_options
          filter :created_at, :date, placeholder: 'Created At'

          column :id
          column :source
          column :event_type, header: 'Event Type'
          column :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
          column :external_id, header: 'External ID', copyable: true
          column :created_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :processed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :error_message
        end

        cm_show page_title: :display_name do
          tab :profile, '' do
            cm_show_section 'General Information' do
              field :id
              field :source
              field :event_type, label: 'Event Type'
              field :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
              field :external_id, label: 'External ID', copyable: true
              field :created_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :processed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
            end

            cm_show_section 'Error Information', display_if: ->(record) { record.failed? } do
              field :error_message
            end

            cm_show_section 'Payload' do
              field :payload, field_type: :custom, helper_method: :format_webhook_payload
            end
          end
        end
      end
    end
  end
end

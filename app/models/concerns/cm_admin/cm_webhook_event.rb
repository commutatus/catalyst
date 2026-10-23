module CmAdmin
  module CmWebhookEvent
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {
      created: 'cm-badge-gray',
      received: 'cm-badge-blue',
      processed: 'cm-badge-green',
      failed: 'cm-badge-red'
    }.freeze

    included do
      cm_admin do
        actions only: %i[index show]
        display_name 'Webhook Events'
        icon_name 'fa-solid fa-webhook'

        cm_index do
          filter :search_across, :search, filter_with: :search_across,
                                          placeholder: 'Search by ID, UUID, Event Type, Event ID, Error'
          filter :status, :multi_select, placeholder: 'Status'
          filter :service, :multi_select, placeholder: 'Service', display_name: 'Service',
                                          helper_method: :cm_webhook_event_service_options,
                                          filter_with: :for_service
          filter :event_type, :multi_select, placeholder: 'Event Type', display_name: 'Event Type',
                                             helper_method: :cm_webhook_event_type_options
          filter :created_at, :date, placeholder: 'Created At'

          column :id
          column :display_service, header: 'Service'
          column :event_type, header: 'Event Type'
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :event_id, header: 'Event ID', copyable: true
          column :eventable, header: 'Associated Record', field_type: :custom, helper_method: :format_eventable
          column :recipient, header: 'Recipient', field_type: :custom, helper_method: :format_event_recipient
          column :created_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :processed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :error_message, field_type: :custom, helper_method: :format_event_error_message
        end

        cm_show page_title: :display_name do
          tab :profile, '' do
            cm_show_section 'General Information' do
              field :id
              field :uuid, label: 'UUID', copyable: true
              field :display_service, label: 'Service'
              field :event_type, label: 'Event Type'
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :event_id, label: 'Event ID', copyable: true
              field :eventable, label: 'Associated Record', field_type: :custom, helper_method: :format_eventable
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

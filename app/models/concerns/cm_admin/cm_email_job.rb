module CmAdmin
  module CmEmailJob
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {
      processing: 'cm-badge-blue',
      success: 'cm-badge-green',
      failed: 'cm-badge-red'
    }.freeze

    included do
      cm_admin do
        actions only: %i[index show]
        set_display_name 'Email Jobs'
        set_icon 'fa-solid fa-envelope-circle-check'

        cm_index do
          filter :search_across, :search, placeholder: 'Search by Message ID, Subject, Record ID, Failure Reason'
          filter :status, :multi_select, placeholder: 'Status',
                                         collection: [%w[Success success], %w[Failed failed], %w[Processing processing]]
          filter :created_at, :date, placeholder: 'Created At'
          filter :module_name, :search, placeholder: 'Module'
          filter :triggered_by_type, :multi_select, placeholder: 'Triggered By',
                                                     collection: [%w[User user], %w[System system], ['Scheduled Job', 'scheduled_job']]
          filter :from_email, :search, placeholder: 'From Email'
          filter :to, :search, placeholder: 'Recipient Email'

          sort_column :created_at
          sort_direction :desc

          column :message_id, header: 'Message ID'
          column :subject
          column :to, header: 'Recipient'
          column :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
          column :created_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :module_name, header: 'Module'
          column :record_display, header: 'Record' do |record|
            record.record_url ? "#{record.module_name} ##{record.record_id}" : '-'
          end
          column :from_email, header: 'Sender'
          column :triggered_by_type, header: 'Triggered By'
          column :failure_reason
        end

        cm_show page_title: :subject do
          tab :profile, '' do
            cm_show_section 'General Information' do
              field :message_id
              field :subject
              field :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
              field :created_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :module_name, label: 'Module'
              field :record_url, field_type: :link, label: 'Record'
              field :triggered_by_type, label: 'Triggered By'
              field :triggered_by_id, label: 'Triggered By User ID'
            end

            cm_show_section 'Recipients' do
              field :to
              field :cc
              field :bcc
            end

            cm_show_section 'Sender Information' do
              field :from_email, label: 'From Email'
              field :from_name, label: 'From Name'
              field :reply_to, label: 'Reply To'
            end

            cm_show_section 'Failure Information', display_if: ->(record) { record.failed? } do
              field :failed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :failure_reason
              field :error_code
              field :raw_error_response
            end

            cm_show_section 'Technical Details' do
              field :template_name, label: 'Template'
              field :partial_file_path
              field :in_reply_to
              field :references
              field :delivery_method_options
              field :attachment_metadata
            end
          end
        end
      end
    end
  end
end

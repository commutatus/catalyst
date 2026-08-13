# frozen_string_literal: true

module CmAdmin
  module CmCronJob
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = { disabled: 'cm-badge-yellow', processing: 'cm-badge-orange', success: 'cm-badge-green', scheduled: 'cm-badge-gray',
                         active: 'cm-badge-green', failed: 'cm-badge-red' }.freeze
    included do
      cm_admin do
        actions except: %i[import]
        set_display_name 'Cron Job'
        set_icon 'fa-regular fa-clock'
        cm_index do
          filter %i[], :search, placeholder: 'Search'
          filter :status, :single_select, placeholder: 'Status',
                                          collection: [%w[Active active], %w[Disabled disabled]]
          filter :last_run_at, :date, placeholder: 'Last Run At'
          filter :last_run_status, :single_select, placeholder: 'Last Run Status',
                                                   collection: [%w[Scheduled scheduled], %w[Processing processing], %w[Success success], %w[Failed failed]], filter_with: :filter_last_run_status

          sortable_columns [
            { column: 'name', display_name: 'Name' },
            { column: 'updated_at', display_name: 'Updated At' },
            { column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc' }
          ]

          column :name
          column :status, field_type: :tag, tag_class: STATUS_TAG_COLOR, header: 'Job Status'
          column :cron_string
          column :last_run_status, field_type: :tag, tag_class: STATUS_TAG_COLOR, header: 'Run Status'
          column :next_run_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :last_run_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
        end

        cm_show page_title: :name do
          tab :profile, '' do
            custom_action name: 'disable_job', display_name: 'Disable Job', route_type: 'member', verb: 'patch',
                          icon_name: 'fa-solid fa-ban',
                          path: ':id/disable_job', display_type: :button, display_if: lambda(&:active?) do
              @job = ::CmCronJob.find(params[:id])
              @job&.disable_job!
              @job
            end

            custom_action name: 'enable_job', display_name: 'Enable Job', route_type: 'member', verb: 'patch',
                          icon_name: 'fa-solid fa-ban',
                          path: ':id/enable_job', display_type: :button, display_if: lambda(&:disabled?) do
              @job = ::CmCronJob.find(params[:id])
              @job&.active!
              @job
            end

            custom_action name: 'execute_job', display_name: 'Execute Job', route_type: 'member', verb: 'patch',
                          icon_name: 'fa-solid fa-person-running',
                          path: ':id/execute_job', display_type: :button, display_if: lambda(&:active?) do
              @job = ::CmCronJob.find(params[:id])
              @job&.execute_job!
              @job
            end

            cm_show_section 'Cron Job Details' do
              field :name
              field :cron_string
              field :command
              field :status, field_type: :tag, tag_class: STATUS_TAG_COLOR, label: 'Job Status'
              field :last_run_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :next_run_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :last_run_status, field_type: :tag, tag_class: STATUS_TAG_COLOR, display_if: lambda { |record|
                record.last_run_log.present?
              }
              field :last_run_output, display_if: ->(record) { record.last_run_log.present? }
            end

            cm_section 'Notifications', display_if: ->(record) { record.notifiables.present? } do
              nested_form_field :notifiables do
                field :notification_type, field_type: :enum
                field :value, field_type: :link
              end
            end

            cm_show_section 'Log Details' do
              field :created_at, field_type: :date, format: '%d %b, %Y'
              field :updated_at, field_type: :date, format: '%d %b, %Y', label: 'Last Updated At'
            end
          end

          tab :logs, 'cm_cron_job_logs', associated_model: :cron_job_logs, layout_type: 'cm_association_index',
                                         associated_model_name: 'CmCronJobLog' do
            column :started_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
            column :completed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
            column :status, field_type: :tag, header: 'Status', tag_class: STATUS_TAG_COLOR
            column :cron_job_link, field_type: :link, header: 'Logs', link_text: 'View Logs'
          end
        end

        cm_new page_title: 'Add Cron Job', page_description: 'Enter all details to add Cron Job' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :cron_string, input_type: :string
            form_field :command, input_type: :string
            form_field :notification_emails, input_type: :text, label: 'Notification Emails',
                                             helper_text: 'Comma-separated email addresses for notifications (e.g., admin@example.com, user@example.com)'
          end
          cm_section 'Notifications' do
            nested_form_field :notifiables do
              form_field :notification_type, input_type: :single_select, label: 'Type'
              form_field :value, label: 'Value'
            end
          end
        end

        cm_edit page_title: 'Edit Cron Job', page_description: 'Enter all details to edit Cron Job' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :cron_string, input_type: :string
            form_field :command, input_type: :string
          end
          cm_section 'Notifications' do
            nested_form_field :notifiables do
              form_field :notification_type, input_type: :single_select, label: 'Type'
              form_field :value, label: 'Value'
            end
          end
        end
      end
    end
  end
end

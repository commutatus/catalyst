# frozen_string_literal: true

module CmAdmin
  module CmCronJobLog
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = { disabled: 'cm-badge-yellow', processing: 'cm-badge-orange', success: 'cm-badge-green', scheduled: 'cm-badge-gray',
                         active: 'cm-badge-green', failed: 'cm-badge-red' }.freeze
    included do
      cm_admin do
        actions only: %i[index show export]
        set_icon 'fa-regular fa-clock'
        set_display_name 'Cron Job Log'
        visible_on_sidebar false
        cm_index do
          sortable_columns [
            { column: 'started_at', display_name: 'Started At' },
            { column: 'completed_at', display_name: 'Completed At', default: true, default_direction: 'desc' },
            { column: 'updated_at', display_name: 'Updated At' },
            { column: 'created_at', display_name: 'Created At' }
          ]

          filter %i[], :search, placeholder: 'Search'
          filter :status, :single_select, placeholder: 'Status',
                                          collection: [%w[Scheduled scheduled], %w[Processing processing], %w[Success success], %w[Failed failed]]
          filter :completed_at, :date, placeholder: 'Completed At'

          sort_column :last_run_at
          sort_direction :desc

          column :cron_job_name, header: 'Cron Job'
          column :started_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :completed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :status, field_type: :tag, header: 'Status', tag_class: STATUS_TAG_COLOR
        end

        cm_show page_title: :cron_job_name do
          tab :profile, '' do
            cm_show_section 'Log Details' do
              field :cron_job_name, label: 'Cron Job'
              field :started_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :completed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :status, field_type: :tag, label: 'Status', tag_class: STATUS_TAG_COLOR
            end
            cm_show_section 'Job Run Results' do
              field :format_log_output, label: 'Logs', field_type: :rich_text
            end
          end
        end
      end
    end
  end
end

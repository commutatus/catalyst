# frozen_string_literal: true

module CmAdmin
  module CmCronJobLog
    extend ActiveSupport::Concern
    STATUS_TAG_COLOR = { disabled: 'active-two', processing: 'active-three', success: 'bg-success', scheduled: 'neutral',
                         active: 'completed', failed: 'danger' }.freeze
    included do
      cm_admin do
        actions only: %i[index show export]
        set_icon 'fa fa-user'
        set_display_name 'Cron Job Log'
        cm_index do
          page_title 'Cron Job Logs'

          filter %i[name], :search, placeholder: 'Search'
          filter :status, :single_select, placeholder: 'Status',
                                          collection: [%w[Processing processing], %w[Success success], %w[Failed failed], %w[Scheduled scheduled]], filter_with: :status
          filter :completed_at, :date, placeholder: 'Completed At'

          sort_column :last_run_at
          sort_direction :desc

          column :cron_job_name, header: 'Cron Job'
          column :completed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
          column :change_log_status, field_type: :tag, header: 'Status', tag_class: STATUS_TAG_COLOR
        end

        cm_show page_title: :cron_job_name do
          tab :profile, '' do
            cm_show_section 'Log Details' do
              field :cron_job_name, label: 'Cron Job'
              field :completed_at, field_type: :datetime, format: '%H:%M:%S, %d %b, %Y'
              field :change_log_status, field_type: :tag, label: 'Status', tag_class: STATUS_TAG_COLOR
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

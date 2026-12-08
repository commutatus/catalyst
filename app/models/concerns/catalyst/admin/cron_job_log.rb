# frozen_string_literal: true

module Catalyst
  module Admin::CronJobLog
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {disabled: "ct-badge-yellow", processing: "ct-badge-orange", success: "ct-badge-green", scheduled: "ct-badge-gray",
                        active: "ct-badge-green", failed: "ct-badge-red"}.freeze
    included do
      catalyst do
        actions only: %i[index show export]
        icon_name "fa-regular fa-clock"
        display_name "Cron Job Log"
        visible_on_sidebar false

        index do
          sort column: "started_at", display_name: "Started At", default: true, default_direction: "desc"
          sort column: "completed_at", display_name: "Completed At"
          sort column: "updated_at", display_name: "Updated At"
          sort column: "created_at", display_name: "Created At"

          filter %i[], :search, placeholder: "Search"
          filter :status, :single_select, placeholder: "Status", helper_method: :ct_cron_job_log_status_options
          filter :completed_at, :date, placeholder: "Completed At"

          column :cron_job_name, header: "Cron Job"
          column :started_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
          column :completed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
          column :duration, header: "Duration", custom_method: :duration
          column :status, field_type: :badge, header: "Status", badge_class: STATUS_TAG_COLOR
        end

        show page_title: :cron_job_name do
          tab :profile, "" do
            show_section "Log Details" do
              field :cron_job_name, label: "Cron Job"
              field :started_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
              field :completed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
              field :status, field_type: :badge, label: "Status", badge_class: STATUS_TAG_COLOR
            end
            show_section "Job Run Results" do
              field :format_log_output, label: "Logs", field_type: :rich_text
            end
          end
        end
      end
    end
  end
end

# frozen_string_literal: true

module Catalyst
  module Admin::CronJob
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {disabled: "ct-badge-yellow", processing: "ct-badge-orange", success: "ct-badge-green", scheduled: "ct-badge-gray",
                        active: "ct-badge-green", failed: "ct-badge-red"}.freeze
    included do
      catalyst do
        actions except: %i[import]
        mcp_actions only: %i[list get aggregate create update]
        display_name "Cron Job"
        icon_name "fa-solid fa-clock"
        index do
          filter %i[], :search, placeholder: "Search"
          filter :status, :single_select, placeholder: "Status"
          filter :last_run_at, :date, placeholder: "Last Run At"
          filter :last_run_status, :single_select, placeholder: "Last Run Status",
            helper_method: :ct_cron_job_log_status_options, filter_with: :filter_last_run_status

          sort column: "name", display_name: "Name"
          sort column: "updated_at", display_name: "Updated At"
          sort column: "last_run_at", display_name: "Last Run At", default: true, default_direction: "desc"
          sort column: "created_at", display_name: "Created At"

          column :name
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, header: "Job Status"
          column :cron_string
          column :next_run_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y", header: "Next Run At"
          column :last_run_status, field_type: :badge, badge_class: STATUS_TAG_COLOR, header: "Run Status"
          column :last_run_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
        end

        show page_title: :name do
          tab :profile, "" do
            custom_action name: "disable_job", display_name: "Disable Job", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-ban",
              path: ":id/disable_job", display_type: :button, display_if: lambda(&:active?) do
              @job = ::Catalyst::CronJob.find(params[:id])
              @job&.disabled!
              @job
            end

            custom_action name: "enable_job", display_name: "Enable Job", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-ban",
              path: ":id/enable_job", display_type: :button, display_if: lambda(&:disabled?) do
              @job = ::Catalyst::CronJob.find(params[:id])
              @job&.active!
              @job
            end

            custom_action name: "execute_job", display_name: "Execute Job", route_type: "member", verb: "patch",
              icon_name: "fa-solid fa-person-running",
              path: ":id/execute_job", display_type: :button, display_if: lambda(&:active?) do
              @job = ::Catalyst::CronJob.find(params[:id])
              @job&.execute_job
              @job
            end

            show_section "Cron Job Details" do
              field :name
              field :cron_string
              field :time_zone
              field :next_run_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
              field :command
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, label: "Job Status"
              field :last_run_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
              field :last_run_status, field_type: :badge, badge_class: STATUS_TAG_COLOR, display_if: lambda { |record|
                record.last_run_log.present?
              }
              field :last_run_output, display_if: ->(record) { record.last_run_log.present? }
            end

            section "Notifications", display_if: ->(record) { record.notifiables.present? } do
              nested_form_field :notifiables do
                field :notification_type, field_type: :enum
                field :value, field_type: :link
              end
            end

            show_section "Log Details" do
              field :created_at, field_type: :date, format: "%d %b, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y", label: "Last Updated At"
            end
          end

          tab :logs, "ct_cron_job_logs", associated_model: :cron_job_logs, layout_type: "ct_association_index",
            associated_model_name: "Catalyst::CronJobLog" do
            column :started_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
            column :completed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
            column :scheduled_for, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y"
            column :trigger, header: "Trigger"
            column :duration, header: "Duration", custom_method: :duration
            column :status, field_type: :badge, header: "Status", badge_class: STATUS_TAG_COLOR
            column :cron_job_link, field_type: :link, header: "Logs", link_text: "View Logs"
          end
        end

        new page_title: "Add Cron Job", page_description: "Enter all details to add Cron Job" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :cron_string, input_type: :string
            form_field :time_zone, input_type: :string,
              helper_text: "Time zone the schedule runs in, such as UTC or Asia/Kolkata. Defaults to UTC."
            form_field :command, input_type: :string
            form_field :notification_emails, input_type: :text, label: "Notification Emails",
              helper_text: "Comma-separated email addresses for notifications (e.g., admin@example.com, user@example.com)"
          end
          section "Notifications" do
            nested_form_field :notifiables do
              form_field :notification_type, input_type: :single_select, label: "Type"
              form_field :value, label: "Value"
            end
          end
        end

        edit page_title: "Edit Cron Job", page_description: "Enter all details to edit Cron Job" do
          section "Details" do
            form_field :name, input_type: :string
            form_field :cron_string, input_type: :string
            form_field :time_zone, input_type: :string,
              helper_text: "Time zone the schedule runs in, such as UTC or Asia/Kolkata. Defaults to UTC."
            form_field :command, input_type: :string
          end
          section "Notifications" do
            nested_form_field :notifiables do
              form_field :notification_type, input_type: :single_select, label: "Type"
              form_field :value, label: "Value"
            end
          end
        end
      end
    end
  end
end

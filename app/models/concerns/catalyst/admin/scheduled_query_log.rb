# frozen_string_literal: true

module Catalyst
  module Admin::ScheduledQueryLog
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = Admin::ScheduledQuery::STATUS_TAG_COLOR
    included do
      catalyst do
        actions only: %i[index show export]
        icon_name "fa-regular fa-clock"
        display_name "Scheduled Query Log"
        visible_on_sidebar false

        index do
          sort column: "started_at", display_name: "Started At", default: true, default_direction: "desc"
          sort column: "completed_at", display_name: "Completed At"
          sort column: "updated_at", display_name: "Updated At"
          sort column: "created_at", display_name: "Created At"

          filter %i[], :search, placeholder: "Search"
          filter :status, :single_select, placeholder: "Status"
          filter :completed_at, :date, placeholder: "Completed At"

          column :scheduled_query_name, header: "Scheduled Query"
          column :started_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
          column :completed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
          column :duration, header: "Duration", custom_method: :duration
          column :status, field_type: :badge, header: "Status", badge_class: STATUS_TAG_COLOR
        end

        show page_title: :scheduled_query_name do
          tab :profile, "" do
            show_section "Log Details" do
              field :scheduled_query_name, label: "Scheduled Query"
              field :started_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
              field :completed_at, field_type: :datetime, format: "%H:%M:%S, %d %b, %Y %Z"
              field :status, field_type: :badge, label: "Status", badge_class: STATUS_TAG_COLOR
            end
            show_section "Run Results" do
              field :format_log_output, label: "Result", field_type: :rich_text
            end
          end
        end
      end
    end
  end
end

module Catalyst
  module Admin::DemoFormDefaultFilterWith
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: []
        icon_name "fa fa-database"

        index do
          page_title "Demo Form Default Filter With"

          filter %i[name], :search, placeholder: "Search", filter_with: :custom_search, active_by_default: true, default_value: -> { "Alpha" }
          filter :status, :multi_select, helper_method: :select_options_for_demo_form_default_filter_with_status, filter_with: :custom_status_filter, active_by_default: true, default_value: lambda {
            ["published"]
          }
          filter :is_active, :single_select, helper_method: :select_options_for_is_active, filter_with: :custom_is_active_filter, active_by_default: true, default_value: lambda {
            "true"
          }
          filter :age, :range, placeholder: "Form Age", filter_with: :custom_age_range, active_by_default: true, default_value: -> { "18 to 30" }
          filter :created_at, :date, placeholder: "Created at", filter_with: :custom_created_at_range, active_by_default: true, default_value: lambda {
            "#{7.days.ago.to_date} to #{Date.today}"
          }

          column :id
          column :name
          column :status
          column :user_id
        end
      end
    end
  end
end

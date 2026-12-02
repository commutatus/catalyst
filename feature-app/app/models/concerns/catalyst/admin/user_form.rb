module Catalyst
  module Admin::UserForm
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: [:index]
        icon_name "fa fa-database"

        index do
          page_title "User Form"

          filter %i[name], :search, placeholder: "Search", filter_with: :custom_search
          filter :status, :multi_select, helper_method: :select_options_for_user_form_status, filter_with: :custom_status_filter
          filter :user_id, :single_select, helper_method: :select_options_for_user, filter_with: :custom_user_filter
          filter :email, :string, placeholder: "Search email", filter_with: :custom_email_filter
          filter :age, :range, placeholder: "Form Age", filter_with: :custom_age_range
          filter :created_at, :date, placeholder: "Created at", filter_with: :custom_created_at_range

          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"
          sort column: "updated_at", display_name: "Updated At"
          sort column: "age", display_name: "Age", sort_with: :sort_by_age_nulls_first
          sort column: "name", display_name: "Name", sort_with: :sort_by_name_case_insensitive
          sort column: "user_full_name", display_name: "User Full Name", sort_with: :sort_by_user_full_name
          sort column: "status", display_name: "Status", sort_with: :sort_by_status_custom

          column :id
          column :name
          column :status
          column :user_id
          column :age
          column :created_at
          column :updated_at
        end
      end
    end
  end
end

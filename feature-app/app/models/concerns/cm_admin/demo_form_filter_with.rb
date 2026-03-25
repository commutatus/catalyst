module CmAdmin
  module DemoFormFilterWith
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-database'

        cm_index do
          page_title 'Demo Form Filter With'

          filter %i[name], :search, placeholder: 'Search', filter_with: :custom_search
          filter :status, :multi_select, helper_method: :select_options_for_demo_form_filter_with_status, filter_with: :custom_status_filter
          filter :user_id, :single_select, helper_method: :select_options_for_user, filter_with: :custom_user_filter
          filter :age, :range, placeholder: 'Form Age', filter_with: :custom_age_range
          filter :created_at, :date, placeholder: 'Created at', filter_with: :custom_created_at_range

          column :id
          column :name
          column :status
          column :user_id
        end
      end
    end
  end
end

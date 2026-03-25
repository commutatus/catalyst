module CmAdmin
  module DemoFormDefault
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-database'

        cm_index do
          page_title 'Demo Form Default'

          filter %i[name], :search, placeholder: 'Search', active_by_default: true, default_value: -> { 'Alpha' }
          filter :status, :multi_select, helper_method: :select_options_for_demo_form_default_status, active_by_default: true, default_value: -> { ['published'] }
          filter :user_id, :single_select, helper_method: :select_options_for_user, active_by_default: true, default_value: -> { ::User.first&.id }
          filter :age, :range, placeholder: 'Form Age', active_by_default: true, default_value: -> { '18 to 30' }
          filter :created_at, :date, placeholder: 'Created at', active_by_default: true, default_value: -> { "#{7.days.ago.to_date} to #{Date.today}" }

          column :id
          column :name
          column :status
          column :user_id
        end
      end
    end
  end
end

module CmAdmin
  module Blocks
    module DefaultFiltersIndex
      INDEX = proc do |title:, status_helper:, filter_with: {}|
        cm_index do
          page_title title

          filter %i[name], :search, placeholder: "Search", filter_with: filter_with[:name], active_by_default: true, default_value: -> { "Alpha" }
          filter :status, :multi_select, helper_method: status_helper, filter_with: filter_with[:status], active_by_default: true, default_value: -> { ["published"] }
          filter :is_active, :single_select, helper_method: :select_options_for_is_active, filter_with: filter_with[:is_active], active_by_default: true, default_value: -> { "true" }
          filter :age, :range, placeholder: "Form Age", filter_with: filter_with[:age], active_by_default: true, default_value: -> { "18 to 30" }
          filter :created_at, :date, placeholder: "Created at", filter_with: filter_with[:created_at], active_by_default: true, default_value: -> { "#{7.days.ago.to_date} to #{Date.today}" }

          column :id
          column :name
          column :status
          column :user_id
        end
      end
    end
  end
end

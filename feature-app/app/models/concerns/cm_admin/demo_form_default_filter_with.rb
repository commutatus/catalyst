module CmAdmin
  module DemoFormDefaultFilterWith
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        icon_name "fa fa-database"

        use_block CmAdmin::Blocks::DefaultFiltersIndex::INDEX,
          title: "Demo Form Default Filter With",
          status_helper: :select_options_for_demo_form_default_filter_with_status,
          filter_with: {
            name: :custom_search, status: :custom_status_filter, is_active: :custom_is_active_filter,
            age: :custom_age_range, created_at: :custom_created_at_range
          }
      end
    end
  end
end

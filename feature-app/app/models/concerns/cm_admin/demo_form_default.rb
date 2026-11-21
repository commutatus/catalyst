module CmAdmin
  module DemoFormDefault
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        icon_name "fa fa-database"

        use_block CmAdmin::Blocks::DefaultFiltersIndex::INDEX,
          title: "Demo Form Default", status_helper: :select_options_for_demo_form_default_status
      end
    end
  end
end

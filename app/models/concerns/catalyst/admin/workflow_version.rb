module Catalyst
  module Admin::WorkflowVersion
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: %i[index show]
        display_name "Workflow Version"
        icon_name "fa-solid fa-code-branch"
        visible_on_sidebar false
        policy_scopes [{display_name: "Own Workflow Versions", scope_name: :only_owned}]

        index do
          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          column :number, header: "Version"
          column :step_summary, header: "Steps"
          column :created_by_name, header: "Created By"
          column :created_at, field_type: :datetime
        end

        show page_title: :step_summary do
          tab :profile, "" do
            section "Version" do
              field :number
              field :created_by_name, label: "Created By"
              field :created_at, field_type: :datetime
              field :definition_pretty, label: "Definition"
            end
          end
        end
      end
    end
  end
end

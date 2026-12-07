module Catalyst
  module Admin::WorkflowRun
    extend ActiveSupport::Concern

    DATETIME_FORMAT = "%H:%M:%S, %d %b %Y".freeze

    included do
      catalyst do
        actions only: %i[index show]
        display_name "Workflow Run"
        icon_name "fa-solid fa-list-check"
        visible_on_sidebar false
        policy_scopes [{display_name: "Own Workflow Runs", scope_name: :only_owned}]

        index do
          filter :state, :single_select, placeholder: "State"
          filter :scheduled_for, :date, placeholder: "Scheduled For"

          sort column: "scheduled_for", display_name: "Scheduled For", default: true, default_direction: "desc"

          eager_load_associations [:workflow, :workflow_version]

          column :workflow_name, header: "Workflow"
          column :scheduled_for, field_type: :datetime, format: DATETIME_FORMAT
          column :trigger
          column :state, field_type: :badge, badge_class: Catalyst::WorkflowRun::STATE_BADGE_CLASS
          column :duration
          column :output_summary, header: "Result"
        end

        show page_title: :workflow_name do
          tab :profile, "" do
            section "Run Details" do
              field :workflow_name, label: "Workflow"
              field :version_number, label: "Version"
              field :trigger
              field :state, field_type: :badge, badge_class: Catalyst::WorkflowRun::STATE_BADGE_CLASS
              field :scheduled_for, field_type: :datetime, format: DATETIME_FORMAT
              field :started_at, field_type: :datetime, format: DATETIME_FORMAT
              field :completed_at, field_type: :datetime, format: DATETIME_FORMAT
              field :duration
              field :output_summary, label: "Result"
              field :error_message, display_if: ->(run) { run.error_message.present? }
            end

            section "Steps" do
              nested_form_field :step_runs do
                field :position
                field :kind
                field :state
                field :output_summary, label: "Output"
                field :error_message
              end
            end
          end
        end
      end
    end
  end
end

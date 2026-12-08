# frozen_string_literal: true

module Catalyst
  # Lists the actions and dashboards cmaibot added from data. The generic MCP tools list, get, create, delete, activate
  # and disable them under the matching permissions; New also unlocks extension_options, which tells cmaibot what a
  # model allows. Users without these can still use extensions others added, given the extension's own permission on
  # its model.
  module Admin::Extension
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions only: %i[index show new create destroy]
        mcp_actions only: %i[list get create destroy activate disable]
        display_name "Extension"
        icon_name "fa-solid fa-puzzle-piece"

        index do
          page_title "Extensions"

          filter %i[label key target_model], :search, placeholder: "Search"

          sort column: "created_at", display_name: "Created At", default: true, default_direction: "desc"

          column :label
          column :kind
          column :target_model, header: "Model"
          column :key
          column :status, field_type: :badge, badge_class: ::Catalyst::Extension::STATUS_BADGE_CLASS
          column :created_at, field_type: :date
        end

        new page_title: "Add Extension",
          page_description: "Usually added through cmaibot. Settings depend on the kind; extension_options lists them per model." do
          section "Extension" do
            form_field :kind, input_type: :single_select, collection: Catalyst::Extensions.kinds.keys.map { |kind| [kind.humanize, kind] }
            form_field :target_model, input_type: :string, label: "Model", helper_text: "Catalyst model name, e.g. User"
            form_field :key, input_type: :string, helper_text: "Lowercase letters, digits and underscores; used in the URL"
            form_field :label, input_type: :string
            form_field :settings, input_type: :text,
              helper_text: "JSON object with the kind's settings, e.g. {\"fields\": [\"first_name\", \"last_name\"]}"
          end
        end

        show page_title: :label do
          custom_action name: "activate", display_name: "Activate", path: ":id/activate", icon_name: "fa-solid fa-circle-check",
            route_type: "member", verb: :patch, display_type: :modal, display_if: lambda(&:disabled?),
            modal_configuration: {title: "Activate extension", confirmation_text: "Activate",
                                  description: "It shows again on its model's screens for users with its permission."},
            success_message: ->(_extension) { {header: "Extension activated."} } do
            extension = ::Catalyst::Extension.find(params[:id])
            extension.update(status: :active)
            extension
          end

          custom_action name: "disable", display_name: "Disable", path: ":id/disable", icon_name: "fa-solid fa-circle-pause",
            route_type: "member", verb: :patch, display_type: :modal, display_if: lambda(&:active?),
            modal_configuration: {title: "Disable extension", confirmation_text: "Disable",
                                  description: "It disappears from its model's screens until activated again. Nothing is deleted."},
            success_message: ->(_extension) { {header: "Extension disabled."} } do
            extension = ::Catalyst::Extension.find(params[:id])
            extension.update(status: :disabled)
            extension
          end

          tab :profile, "" do
            section "Extension" do
              field :label
              field :kind
              field :target_model, label: "Model"
              field :key
              field :settings_summary, label: "Settings"
              field :status, field_type: :badge, badge_class: ::Catalyst::Extension::STATUS_BADGE_CLASS
            end
            section "Log Details" do
              field :created_at, field_type: :date
              field :created_by_full_name, label: "Created By"
              field :updated_at, field_type: :date
            end
          end
        end
      end
    end

    def settings_summary = JSON.pretty_generate(settings)
  end
end

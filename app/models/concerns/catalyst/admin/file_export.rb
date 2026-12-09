module Catalyst
  module Admin::FileExport
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {queued: "ct-badge-blue", in_progress: "ct-badge-yellow", success: "ct-badge-green", failed: "ct-badge-red",
                        partial_success: "ct-badge-orange"}.freeze

    # MCP tool descriptions end with "File Export is defined as <DESCRIPTION>".
    DESCRIPTION = <<~TEXT
      an Excel (.xlsx) export of a model's records, built in the background.
      - Creating one (file_export_create) automatically emails the file to the user who creates it: a "Download Excel"
        link, valid for 1 day, sent once the file is ready (usually within a minute). Don't send a separate email about it.
      - To send it to other people too, put their emails in cc. They must be users of this app; other addresses are
        rejected. Only cc people the user asked for.
      - It contains every record matching the filters and sort, with all exportable columns, not just one page.
      - status moves queued -> in_progress -> success (or partial_success / failed with error_message). Use
        file_export_get to check it; export_file_url is set once it has finished.
      - The user needs export permission on the model being exported.
    TEXT

    included do
      catalyst do
        actions only: %i[index show new create]
        icon_name "fa fa-file-export"
        display_name "File Export"
        description DESCRIPTION
        mcp_actions only: %i[list get create]
        policy_scopes [{display_name: "User Only", scope_name: :only_current_user}]
        sort column: "created_at", display_name: "Exported At", default: true, default_direction: "desc"

        index do
          filter %i[id associated_model_name action_name], :search, placeholder: "ID, Table Name"

          filter :associated_model_name, :single_select,
            helper_method: :ct_file_export_model_options,
            placeholder: "Table Name", display_name: "Table Name"
          filter :created_at, :date, placeholder: "Exported At", display_name: "Exported At"

          column :id
          column :display_name, header: "Model Name", field_type: :enum
          column :associated_model_id, header: "Record ID", field_type: :custom, helper_method: :link_to_associated_model
          column :action_name, header: "Action", field_type: :enum
          column :url, field_type: :link, link_text: 'Link <i class="fa fa-arrow-up-right-from-square"></i>', header: "Export URL"
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :export_file_url, field_type: :link, link_text: 'Download <i class="fa fa-download"></i>', header: "Exported File"
          column :created_at, header: "Exported At", field_type: :datetime, format: "%B %d, %Y, %H:%M %p"
          column :exported_by_name, header: "Exported By"
        end

        show page_title: :id do
          tab :profile, "" do
            section "Export Details" do
              field :id, label: "ID"
              field :display_name, label: "Model name"
              field :table_name, label: "Table Name"
              field :associated_model_id, label: "Record ID", field_type: :custom, helper_method: :link_to_associated_model
              field :action_name, label: "Action", field_type: :enum
              field :url, field_type: :link, link_text: 'Link <i class="fa fa-arrow-up-right-from-square"></i>', label: "Export URL"
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :export_file_url, field_type: :link, link_text: 'Download <i class="fa fa-download"></i>', label: "Exported File"
              field :exported_by_name, label: "Exported By"
              field :cc_emails, label: "CC", display_if: ->(record) { record.cc_emails.any? }
            end
            section "Log Details" do
              field :created_at, label: "Exported At", field_type: :datetime, format: "%B %d, %Y, %H:%M %p"
              field :completed_at, label: "Completed At", field_type: :datetime, format: "%B %d, %Y, %H:%M %p"
              field :error_message, display_if: ->(record) { record.error_message.present? }
            end
          end
        end

        # No "Add" button in the UI (exports start from each model's Export button); the form exists so the
        # file_export_create MCP tool has inputs. The Excel file is emailed to the user who creates it.
        new page_title: "New File Export", allow_create_action: -> { false } do
          section "Export" do
            form_field :associated_model_name, input_type: :string, is_required: true, label: "Model",
              helper_text: "Catalyst model to export, e.g. Billing::Invoice. See list_models for registered models."
            form_field :filters_json, input_type: :text, label: "Filters (JSON)",
              helper_text: 'Filter values keyed by column, the same as the list tool, e.g. {"status": "overdue"}'
            form_field :sort_column, input_type: :string, helper_text: "Column to sort the export by"
            form_field :sort_direction, input_type: :string, helper_text: "asc or desc (default asc)"
            form_field :cc, input_type: :string, label: "CC",
              helper_text: "Other people to email the export to, comma-separated, e.g. ann@example.com, raj@example.com. " \
                           "Must be users of this app."
          end
        end
      end
    end
  end
end

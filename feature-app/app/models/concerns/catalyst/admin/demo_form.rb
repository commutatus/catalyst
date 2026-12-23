module Catalyst
  module Admin::DemoForm
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {draft: "ct-badge-yellow", published: "ct-badge-green", rejected: "ct-badge-red", archived: "ct-badge-gray"}.freeze

    included do
      catalyst do
        actions only: []
        mcp_actions only: %i[list get aggregate create update approve activate assign_user
          quick_edit bulk_approve bulk_status_update bulk_delete export_all filtered_count]
        icon_name "fa fa-database"
        policy_scopes [{display_name: "Published", scope_name: "published"}]
        description "Demo forms for testing all Catalyst field types and features."

        index view_type: :kanban do
          page_title "Demo Form"
          kanban_view "status"

          filter %i[name], :search, placeholder: "Search"
          filter :status, :multi_select, helper_method: :select_options_for_demo_form_status
          filter :user_id, :single_select, helper_method: :select_options_for_user
          filter :email, :string, placeholder: "Search email"
          filter :age, :range, placeholder: "Form Age"
          filter :created_at, :date, placeholder: "Created at"
          filter :updated_at, :date, placeholder: "Updated at"

          column :id
          column :name, card_title: true, inline_edit: true
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, inline_edit: true
          column :email, inline_edit: true
          column :is_featured, inline_edit: true, add_to_filter: false
          column :user_id
        end

        show page_title: :name do
          tab :profile, "" do
            section "Demo Form details" do
              field :id
              field :name, inline_edit: true
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR, inline_edit: true
              field :age, field_type: :integer, inline_edit: false
              field :price, field_type: :decimal, display_if: lambda(&:is_active?)
              field :budget, field_type: :money
              field :currency_name
              field :short_code, field_type: :association, association_name: "currency", association_type: "belongs_to",
                label: "Currency Code"
              field :tag_names
              field :category_names
              field :birth_date, field_type: :date, format: "%d-%m-%Y"
              field :last_login_at, field_type: :datetime, format: "%d-%m-%Y %H:%M:%S,%Z"
              field :description, field_type: :text, inline_edit: true
              field :is_featured, inline_edit: true
              field :full_name, field_type: :association, association_type: "belongs_to", association_name: "user"
              field :content, field_type: :rich_text
              field :image, field_type: :image
              field :documents, field_type: :attachment
              field :preference
              field :form_url, field_type: :link, link_text: "View Form"
              field :email
              field :phone
              field :theme_color
              # Flagged inline_edit but left off the edit form, so specs can check it renders as plain text.
              field :api_token, inline_edit: true
            end

            section "Constants" do
              nested_form_field :constant_maps do
                field :name, field_type: :association, association_name: "constant", association_type: "belongs_to"
              end
            end

            section "Active Section", display_if: lambda(&:is_active?) do
              field :is_active, inline_edit: true
            end
          end

          tab :constant_maps, "constant_maps", display_if: lambda(&:is_active?), group_name: "Related Records"

          tab :constants, "constants", associated_model: "constants", layout_type: "ct_association_index",
            display_if: lambda(&:is_active?), group_name: "Related Records" do
            column :id
            column :name
          end

          tab :sub_forms, "sub_forms", associated_model: "sub_forms", layout_type: "ct_association_index", group_name: "Related Records" do
            column :id
            column :name
          end
        end

        new page_title: "Add Demo Form", page_description: "Enter all details to add Demo Form" do
          step "Details" do
            section "Details" do
              form_field :name, input_type: :string, placeholder: "Enter form name", helper_text: "The name should be unique", is_required: true
              form_field :age, input_type: :integer, placeholder: "Enter age", helper_text: "Must be a positive number", is_required: true
              form_field :price, input_type: :decimal, placeholder: "Enter price", helper_text: "Price in USD"
              form_field :currency_id, input_type: :single_select, helper_method: :select_options_for_currency, placeholder: "Select currency"
            end
          end

          step "Attributes" do
            section "Attributes" do
              form_field :tag_ids, input_type: :multi_select, helper_method: :select_options_for_tag, placeholder: "Select tags"
              form_field :category_ids, input_type: :checkbox_group, helper_method: :select_options_for_category
            end
          end

          step "Timeline" do
            section "Timeline" do
              form_field :birth_date, input_type: :date, placeholder: "Select birth date"
              form_field :last_login_at, input_type: :datetime, placeholder: "Select date and time"
            end
          end

          step "Content" do
            section "Content" do
              form_field :description, input_type: :text, placeholder: "Enter description", helper_text: "Provide detailed description"
              form_field :content, input_type: :rich_text, placeholder: "Enter rich content"
            end
          end

          step "Media" do
            section "Media" do
              form_field :image, input_type: :single_file_upload, image_preview: true
              form_field :documents, input_type: :multi_file_upload
            end
          end

          step "Settings" do
            section "Settings" do
              form_field :is_active, input_type: :switch, default_value: ->(record) { record.age < 18 }
              form_field :is_featured, input_type: :check_box
              form_field :user_id, input_type: :radio_button_group, helper_method: :select_options_for_user
              form_field :preference, input_type: :radio_button, helper_method: :select_options_for_preference
              form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status, default_value: "draft"
            end
          end

          step "Constants" do
            section "Constants" do
              nested_form_field :constant_maps, submit_text: "+ Add constant" do
                form_field :constant_id, input_type: :single_select, helper_method: :select_options_for_constant
              end
            end
          end

          step "Contact" do
            section "Contact" do
              form_field :form_url, placeholder: "https://example.com", helper_text: "Must be a valid URL"
              form_field :email, input_type: :email, placeholder: "user@example.com", helper_text: "Enter a valid email address"
              form_field :phone, input_type: :phone, placeholder: "+1 234 567 8900", helper_text: "Include country code"
              form_field :theme_color, input_type: :color_picker, placeholder: "#000000", helper_text: "Pick a theme color"
            end
          end

          section "Constant Maps" do
            nested_form_field :constant_maps, submit_text: "+ Add Constant Map", display_type: :card do
              form_field :constant_id, input_type: :single_select, helper_method: :select_options_for_tag, label: "Constant"
              form_field :file, input_type: :single_file_upload
            end
          end

          step "Sub Forms" do
            section "Sub Forms" do
              nested_form_field :sub_forms, display_type: :table_with_grid, default_view_type: :grid,
                is_positionable: ->(_) { true }, allowed_grid_fields: %i[attachment name],
                grid_column_count: 4, submit_text: "+ Add Sub Form" do
                form_field :attachment, input_type: :single_file_upload, image_preview: true
                form_field :name, label: "Name", placeholder: "Enter name"
              end
            end
          end
        end

        edit page_title: "Edit Demo Form", page_description: "Enter all details to edit Demo Form" do
          step "Details" do
            section "Details" do
              form_field :name, input_type: :string, placeholder: "Enter form name", helper_text: "The name should be unique", is_required: true
              form_field :age, input_type: :integer, placeholder: "Enter age", helper_text: "Must be a positive number", is_required: true
              form_field :price, input_type: :decimal, placeholder: "Enter price", helper_text: "Price in USD"
              form_field :currency_id, input_type: :single_select, helper_method: :select_options_for_currency, placeholder: "Select currency"
            end
          end

          step "Attributes" do
            section "Attributes" do
              form_field :tag_ids, input_type: :multi_select, helper_method: :select_options_for_tag, placeholder: "Select tags"
              form_field :category_ids, input_type: :checkbox_group, helper_method: :select_options_for_category
            end
          end

          step "Timeline" do
            section "Timeline" do
              form_field :birth_date, input_type: :date, placeholder: "Select birth date"
              form_field :last_login_at, input_type: :datetime, placeholder: "Select date and time"
            end
          end

          step "Content & Media" do
            section "Content & Media" do
              form_field :description, input_type: :text, display_if: lambda(&:is_active?)
              form_field :content, input_type: :rich_text, placeholder: "Enter rich content"
              form_field :image, input_type: :single_file_upload, image_preview: true
              form_field :documents, input_type: :multi_file_upload
            end
          end

          step "Settings" do
            section "Settings" do
              form_field :is_active, input_type: :switch
              form_field :is_featured, input_type: :check_box
              form_field :user_id, input_type: :radio_button_group, helper_method: :select_options_for_user
              form_field :preference, input_type: :radio_button, helper_method: :select_options_for_preference
              form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status
            end
          end

          step "Constants" do
            section "Constants" do
              nested_form_field :constant_maps, submit_text: "+ Add constant" do
                form_field :constant_id, input_type: :single_select, helper_method: :select_options_for_constant
                form_field :file, input_type: :single_file_upload
              end
            end
          end

          step "Contact" do
            section "Contact" do
              form_field :form_url, placeholder: "https://example.com", helper_text: "Must be a valid URL"
              form_field :email, input_type: :email, placeholder: "user@example.com", helper_text: "Enter a valid email address"
              form_field :phone, input_type: :phone, placeholder: "+1 234 567 8900", helper_text: "Include country code"
              form_field :theme_color, input_type: :color_picker, placeholder: "#000000", helper_text: "Pick a theme color"
            end
          end

          step "Field Parameter Examples" do
            section "Field Parameter Examples" do
              form_field :status, input_type: :single_select,
                helper_method: :select_options_for_demo_form_status,
                label: "Status (via helper method)"
              form_field :name, input_type: :string, disabled: lambda(&:is_featured?),
                html_attrs: {"data-custom-attr" => "test-value"}, col_size: 6,
                label: "Name (disabled when featured)"
              form_field :preference, input_type: :radio_button_group,
                helper_method: :select_options_for_preference,
                header_html_attrs: {class: "btn btn-outline-primary btn-sm"}
              form_field :renewal_date, input_type: :date, label: "Renewal date (default year selector)",
                html_attrs: {data: {default_year_selector: true}}
            end
          end

          section "Constant Maps" do
            nested_form_field :constant_maps, submit_text: "+ Add Constant Map", display_type: :card do
              form_field :constant_id, input_type: :single_select, helper_method: :select_options_for_tag, label: "Constant"
              form_field :file, input_type: :single_file_upload
            end
          end

          step "Sub Forms" do
            section "Sub Forms" do
              nested_form_field :sub_forms, display_type: :table_with_grid, default_view_type: :grid,
                is_positionable: ->(_) { true }, allowed_grid_fields: %i[attachment name],
                grid_column_count: 4, submit_text: "+ Add Sub Form" do
                form_field :attachment, input_type: :single_file_upload, image_preview: true
                form_field :name, label: "Name", placeholder: "Enter name"
              end
            end
          end
        end

        custom_action name: "approve", display_name: "Approve", route_type: "member", verb: "patch",
          icon_name: "fa-regular fa-circle-check", path: ":id/approve",
          display_type: :modal, display_if: lambda(&:draft?),
          modal_configuration: {title: "Approve Demo Form", description: "Are you sure you want to approve this demo form?", confirmation_text: "Approve"} do
          demo_form = ::DemoForm.find(params[:id])
          demo_form.update!(status: :published)
          demo_form
        end

        custom_action name: "activate", display_name: "Activate", route_type: "member", verb: "post",
          icon_name: "fa-regular fa-power-off", path: ":id/activate",
          display_type: :button, display_if: ->(df) { !df.is_active? } do
          demo_form = ::DemoForm.find(params[:id])
          demo_form.update!(is_active: true)
          demo_form
        end

        custom_action name: "assign_user", display_name: "Assign User", verb: "post", route_type: "member",
          icon_name: "fa-regular fa-user", display_type: :form_modal,
          path: ":id/assign_user",
          modal_configuration: {title: "Select User", confirmation_text: "Assign"} do
          form do
            section "" do
              alert_box body: "This will assign a new user to the demo form.", type: :info
              form_field :user_id, input_type: :radio_button_group, helper_method: :select_options_for_user, label: "User"
            end
          end
          on_submit do
            @demo_form = ::DemoForm.find(params[:id])
            @demo_form.update!(user_id: params.dig(:demo_form, :user_id))
            @demo_form
          end
        end

        custom_action name: "quick_view", display_name: "Quick View", route_type: "member", verb: "get",
          icon_name: "fa-regular fa-eye", path: ":id/quick_view",
          display_type: :button do
          demo_form = ::DemoForm.find(params[:id])
          demo_form
        end

        custom_action name: "export_all", display_name: "Export All", route_type: "collection", verb: "get",
          icon_name: "fa-regular fa-download", path: "export_all",
          display_type: :button do
          ::DemoForm.all
        end

        custom_action name: "filtered_count", display_name: "Filtered Count", route_type: "collection",
          verb: "get", icon_name: "fa-regular fa-hashtag", path: "filtered_count",
          display_type: :route do |records|
          {count: (records || ::DemoForm.all).count}
        end

        custom_action name: "archive", display_name: "Archive", route_type: "member", verb: "put",
          icon_name: "fa-regular fa-box-archive", path: ":id/archive",
          display_type: :modal, display_if: lambda(&:published?),
          modal_configuration: {title: "Archive Demo Form", description: "Are you sure you want to archive this demo form?", confirmation_text: "Archive"} do
          demo_form = ::DemoForm.find(params[:id])
          demo_form.update!(status: :archived)
          demo_form
        end

        custom_action name: "soft_delete", display_name: "Soft Delete", route_type: "member", verb: "delete",
          icon_name: "fa-regular fa-trash", path: ":id/soft_delete",
          display_type: :modal,
          modal_configuration: {title: "Soft Delete Demo Form", description: "This will mark the form as deleted", confirmation_text: "Delete"} do
          demo_form = ::DemoForm.find(params[:id])
          demo_form.update!(is_active: false)
          demo_form
        end

        custom_action name: "detailed_view", display_name: "Detailed View",
          route_type: "member", verb: "get",
          icon_name: "fa-regular fa-file-lines", path: ":id/detailed_view",
          display_type: :modal,
          modal_configuration: {title: "Demo Form Details", confirmation_text: "Close"} do
          demo_form = ::DemoForm.find(params[:id])
          demo_form
        end

        custom_action name: "quick_edit", display_name: "Quick Edit",
          route_type: "member", verb: "post",
          icon_name: "fa-regular fa-pen-to-square", path: ":id/quick_edit",
          display_type: :form_modal,
          modal_configuration: {title: "Quick Edit Form", confirmation_text: "Update"} do
          form do
            section "" do
              alert_box body: "Quickly edit form details", type: :info
              form_field :name, input_type: :string, label: "Form Name"
              form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status, label: "Status"
              form_field :description, input_type: :text, label: "Description"
            end
          end
          on_submit do
            @demo_form = ::DemoForm.find(params[:id])
            @demo_form.update!(name: params.dig(:demo_form, :name), status: params.dig(:demo_form, :status))
            @demo_form
          end
        end

        custom_action name: "toggle_favorite", display_name: "Toggle Favorite", route_type: "member", verb: "post",
          icon_name: "fa-regular fa-star", path: ":id/toggle_favorite",
          display_type: :button, display_if: ->(df) { !df.is_featured? } do
          demo_form = ::DemoForm.find(params[:id])
          demo_form.update!(is_featured: true)
          demo_form
        end

        custom_action name: "styled_action", display_name: "Styled Action", route_type: "member", verb: "post",
          icon_name: "fa-regular fa-palette", icon_style: "--fa-primary-color: #ff6b6b; --fa-secondary-color: #4ecdc4;",
          path: ":id/styled_action", display_type: :button do
          demo_form = ::DemoForm.find(params[:id])
          demo_form
        end

        custom_action name: "detailed_view_page", display_name: "Detailed View Page", page_title: "Demo Form Details",
          page_description: "View detailed information about this demo form",
          route_type: "member", verb: "get",
          icon_name: "fa-regular fa-file-lines", path: ":id/detailed_view_page",
          display_type: :page, partial: "catalyst/demo_form/detailed_view" do
          demo_form = ::DemoForm.find(params[:id])
          demo_form
        end

        custom_action name: "quick_edit_page", display_name: "Quick Edit Page", page_title: "Quick Edit Form",
          page_description: "Quickly edit form details",
          route_type: "member", verb: "post",
          icon_name: "fa-regular fa-pen-to-square", path: ":id/quick_edit_page",
          display_type: :form_modal,
          modal_configuration: {title: "Quick Edit Form", confirmation_text: "Update"} do
          form do
            section "" do
              alert_box body: "Quickly edit form details", type: :info
              form_field :name, input_type: :string, label: "Form Name"
              form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status, label: "Status"
            end
          end
          on_submit do
            @demo_form = ::DemoForm.find(params[:id])
            @demo_form.update!(name: params.dig(:demo_form, :name), status: params.dig(:demo_form, :status))
            @demo_form
          end
        end

        custom_action name: "bulk_upload_media", display_name: "Bulk Upload Media", route_type: "member",
          icon_name: "fa-regular fa-image", verb: :patch, display_type: :form_modal,
          path: ":id/bulk_upload_media",
          modal_configuration: {title: "Bulk Upload Media", confirmation_text: "Upload Media"},
          success_message: ->(_obj) { {header: "Media items uploaded successfully."} } do
          form do
            section "" do
              alert_box body: "Upload multiple media files at once.", type: :info
              form_field :attachments, input_type: :multi_file_upload, label: "Media Items", is_required: true,
                helper_text: "Select one or more files to add to this record."
            end
          end
          on_submit do
            @demo_form = ::DemoForm.find(params[:id])
            @demo_form.transaction do
              Array(params.dig(:demo_form, :attachments)).each do |attachment|
                next if attachment.blank?

                filename = if attachment.respond_to?(:original_filename)
                  attachment.original_filename
                else
                  ActiveStorage::Blob.find_signed(attachment)&.filename&.to_s || "Media item"
                end
                sub_form = @demo_form.sub_forms.new(name: filename)
                sub_form.attachment.attach(attachment)
                sub_form.save!
              end
            end
            @demo_form
          end
        end

        bulk_action name: "bulk_publish_with_banner", display_name: "Bulk Publish with Banner",
          redirection_url: "#{Catalyst::Engine.mount_path}/demo_forms", icon_name: "fa-regular fa-paper-plane",
          verb: :post, display_type: :button, alert_type: :banner,
          success_message: lambda { |_records|
            {header: "Bulk Publish Successful",
             body: "Draft demo forms have been published successfully",
             icon: "fa fa-check-circle"}
          } do
          ::DemoForm.where(status: :draft).each { |df| df.update!(status: :published) }
          ::DemoForm.all
        end

        bulk_action name: "bulk_approve", display_name: "Approve",
          redirection_url: "#{Catalyst::Engine.mount_path}/demo_forms", icon_name: "fa-regular fa-circle-check",
          verb: :patch, display_type: :modal,
          modal_configuration: {title: "Approve Demo Forms", description: "Are you sure you want to approve these demo forms?", confirmation_text: "Approve"},
          execution_mode: :individual do |ids|
          demo_forms = ::DemoForm.where(id: ids)
          demo_forms.each { |df| df.update!(status: :published) }
          demo_forms
        end

        bulk_action name: "bulk_status_update", display_name: "Update Status",
          icon_name: "fa-light fa-arrow-progress", display_type: :form_modal,
          success_message: lambda { |records|
            {body: "#{records.size} demo form(s) were updated with the selected status."}
          },
          error_message: lambda { |records|
            {body: "#{records.size} demo form(s) failed to update with the selected status."}
          },
          modal_configuration: {title: "Select Status", confirmation_text: "Submit"} do
          form do
            section "" do
              alert_box body: "You are updating the status for multiple demo forms. The selected status will be applied to all chosen demo forms.",
                type: :warning
              form_field :status, input_type: :single_select, is_required: true, helper_method: :select_options_for_demo_form_status
            end
          end
          on_submit do |ids|
            @demo_forms = ::DemoForm.where(id: ids)
            @demo_forms.each { |df| df.update!(status: params.dig(:demo_form, :status)) }
            @demo_forms
          end
        end

        bulk_action name: "bulk_delete", display_name: "Delete",
          icon_name: "fa-regular fa-trash", verb: :delete,
          display_type: :button, execution_mode: :individual,
          modal_configuration: {title: "Delete Demo Forms", description: "Are you sure you want to delete these demo forms?", confirmation_text: "Delete"} do |ids|
          ::DemoForm.where(id: ids).each(&:destroy!)
        end
      end
    end
  end
end

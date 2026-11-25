module CmAdmin
  module BlogPost
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {draft: "cm-badge-blue", published: "cm-badge-green", archived: "cm-badge-gray"}.freeze

    included do
      cm_admin do
        actions only: []
        icon_name "fa-solid fa-newspaper"
        mobile_tab position: 3, ios_icon: "newspaper", android_icon: "article"

        cm_index do
          page_title "Blog Posts"
          filter %i[title description], :search, placeholder: "Search"
          filter :status, :multi_select, helper_method: :select_options_for_blog_post_status, placeholder: "Status"
          filter :blog_category_id, :single_select, helper_method: :select_options_for_blog_category, placeholder: "Blog Category"
          filter :is_featured, :single_select, collection: [["Yes", true], ["No", false]], filter_with: :featured_filter

          custom_action name: "publish", path: ":id/publish", icon_name: "fa fa-check",
            route_type: "member", verb: :patch, display_type: :form_modal,
            display_if: lambda(&:draft?),
            modal_configuration: {title: "Publish Post", confirmation_text: "Publish"},
            success_message: ->(_obj) { {header: "Blog post published successfully."} } do
            form do
              alert_box body: "Publishing this blog post will make it visible on the live website, " \
                              "and the selected date will be displayed as its published date.",
                type: :info
              cm_section "" do
                form_field :published_at, input_type: :date, label: "Publish Date", is_required: true,
                  helper_text: "You can only publish on today's date or backdate to a past date. Future dates are not allowed.",
                  html_attrs: {data: {max_date: "today"}}
              end
            end
            on_submit do
              blog_post = ::BlogPost.find(params[:id])
              blog_post.publish(published_at: params[:blog_post][:published_at])
              blog_post
            end
          end

          custom_action name: "archive", path: ":id/archive", icon_name: "fa fa-archive",
            route_type: "member", verb: :patch, display_type: :form_modal,
            display_if: ->(obj) { !obj.archived? },
            modal_configuration: {title: "Archive", confirmation_text: "Archive"},
            success_message: ->(_obj) { {header: "Blog post archived successfully."} } do
            form do
              alert_box body: "Archiving this blog post will remove it from public view. The blog can still be edited " \
                              "while archived and can be moved back to Draft later if it needs to be republished.",
                type: :warning
            end
            on_submit do
              blog_post = ::BlogPost.find(params[:id])
              blog_post.archive
              blog_post
            end
          end

          custom_action name: "move_to_draft", display_name: "Move to Draft", path: ":id/move_to_draft",
            icon_name: "fa-solid fa-file-pen", route_type: "member", verb: :patch,
            display_type: :form_modal, display_if: lambda(&:archived?),
            modal_configuration: {title: "Move to Draft", confirmation_text: "Move to Draft"},
            success_message: ->(_obj) { {header: "Blog post moved back to draft."} } do
            form do
              alert_box body: "This blog is currently archived. Moving it to Draft will allow it to go through " \
                              "the publish workflow again before becoming publicly visible.",
                type: :info
            end
            on_submit do
              blog_post = ::BlogPost.find(params[:id])
              blog_post.move_to_draft
              blog_post
            end
          end

          custom_action name: "preview", display_name: "Preview", page_title: "Blog Post Preview",
            page_description: "Preview how this blog post will appear to readers",
            route_type: "member", verb: "get",
            icon_name: "fa-regular fa-eye", path: ":id/preview",
            display_type: :page, partial: "cm_admin/blog_post/preview" do
            blog_post = ::BlogPost.find(params[:id])
            blog_post
          end

          custom_action name: "retitle", display_name: "Retitle", page_title: "Retitle Blog Post",
            route_type: "member", verb: :post, icon_name: "fa-solid fa-heading", path: ":id/retitle",
            display_type: :form_page do
            form do
              cm_section "Title" do
                form_field :title, input_type: :string
              end
            end
            on_submit do
              blog_post = ::BlogPost.find(params[:id])
              blog_post.update(title: params.dig(:blog_post, :title))
              blog_post
            end
          end

          column :id
          column :title
          column :description
          column :slug, viewable: false
          column :preview, field_type: :custom, helper_method: :blog_post_preview_link, header: "Preview"
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :is_featured, header: "Featured?"
        end

        cm_show page_title: :title do
          tab :profile, "" do
            cm_section "Blog Post details" do
              field :id, label: "ID"
              field :title
              field :slug
              field :preview, field_type: :custom, helper_method: :blog_post_preview_link, label: "Preview"
              field :description
              field :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
              field :featured_image, field_type: :image
              field :is_featured, label: "Featured?"
              field :blog_category_name
              field :published_at, label: "Publish Date", field_type: :date, format: "%d %b, %Y",
                display_if: ->(obj) { obj.published_at.present? }
              field :content, field_type: :rich_text
            end
            cm_section "Log Details" do
              field :created_at, field_type: :date, format: "%b %d, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y"
              field :archived_at, field_type: :date, format: "%d %b, %Y",
                display_if: ->(obj) { obj.archived_at.present? }
            end
          end
        end

        cm_new page_title: "Add Blog Post", page_description: "Enter all details to add Blog Post" do
          cm_section "Details" do
            form_field :title
            form_field :description, input_type: :text
            form_field :content, input_type: :rich_text
            form_field :featured_image, input_type: :single_file_upload
            form_field :is_featured, input_type: :switch, label: "Featured?"
            form_field :blog_category_id, input_type: :single_select, helper_method: :select_options_for_blog_category,
              can_create_new_entity: true
          end
        end

        cm_edit page_title: "Edit Blog Post", page_description: "Enter all details to edit Blog Post" do
          cm_section "Details" do
            form_field :title
            form_field :slug
            form_field :description, input_type: :text
            form_field :featured_image, input_type: :single_file_upload
            form_field :is_featured, input_type: :switch, label: "Featured?"
            form_field :blog_category_id, input_type: :single_select, helper_method: :select_options_for_blog_category,
              can_create_new_entity: true
            form_field :published_at, input_type: :date, label: "Publish Date",
              helper_text: "You can only publish on today's date or backdate to a past date. Future dates are not allowed.",
              html_attrs: {data: {max_date: "today"}}
            form_field :content, input_type: :rich_text
          end
        end
      end
    end
  end
end

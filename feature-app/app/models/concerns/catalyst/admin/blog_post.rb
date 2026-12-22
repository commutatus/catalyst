module Catalyst
  module Admin::BlogPost
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = {draft: "ct-badge-blue", published: "ct-badge-green", archived: "ct-badge-gray"}.freeze

    included do
      catalyst do
        actions only: []
        icon_name "fa-solid fa-newspaper"

        use_block Catalyst::Admin::BlogPost::Actions::ALL

        index do
          page_title "Blog Posts"
          filter %i[title description], :search, placeholder: "Search"
          filter :status, :multi_select, helper_method: :select_options_for_blog_post_status, placeholder: "Status"
          filter :blog_category_id, :single_select, helper_method: :select_options_for_blog_category, placeholder: "Blog Category"
          filter :is_featured, :single_select, helper_method: :ct_boolean_filter_options, filter_with: :featured_filter

          column :id
          column :title
          column :description
          column :slug, viewable: false
          column :preview, field_type: :custom, helper_method: :blog_post_preview_link, header: "Preview"
          column :status, field_type: :badge, badge_class: STATUS_TAG_COLOR
          column :is_featured, header: "Featured?"
        end

        show page_title: :title do
          tab :profile, "" do
            section "Blog Post details" do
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
            section "Log Details" do
              field :created_at, field_type: :date, format: "%b %d, %Y"
              field :updated_at, field_type: :date, format: "%d %b, %Y"
              field :archived_at, field_type: :date, format: "%d %b, %Y",
                display_if: ->(obj) { obj.archived_at.present? }
            end
          end
        end

        new page_title: "Add Blog Post", page_description: "Enter all details to add Blog Post" do
          section "Details" do
            form_field :title
            form_field :description, input_type: :text
            form_field :content, input_type: :rich_text
            form_field :featured_image, input_type: :single_file_upload
            form_field :is_featured, input_type: :switch, label: "Featured?"
            form_field :blog_category_id, input_type: :single_select, helper_method: :select_options_for_blog_category,
              can_create_new_entity: true
          end
        end

        edit page_title: "Edit Blog Post", page_description: "Enter all details to edit Blog Post" do
          section "Details" do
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

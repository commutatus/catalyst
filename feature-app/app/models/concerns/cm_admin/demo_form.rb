module CmAdmin
  module DemoForm
    extend ActiveSupport::Concern

    STATUS_TAG_COLOR = { draft: 'bg-warning', published: 'bg-success', rejected: 'bg-danger', archived: 'bg-secondary' }.freeze

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-database'

        cm_index do
          page_title 'Demo Form'

          filter %i[name], :search, placeholder: 'Search'
          filter :name, :multi_select, helper_method: :select_options_for_demo_form_names
          filter :status, :multi_select, helper_method: :select_options_for_demo_form_status
          filter :user_id, :single_select, helper_method: :select_options_for_user
          filter :age, :range, placeholder: 'Form Age'
          filter :created_at, :date, placeholder: 'Created at'
          filter :updated_at, :date, placeholder: 'Updated at'

          column :id
          column :name
          column :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
          column :user_id

          custom_action name: 'publish', route_type: 'member', verb: 'post', path: ':id/publish', display_type: :button, icon_name: 'fa fa-check' do
            publish = ::DemoForm.find(params[:id])
            publish.update!(status: :published)
          end
        end

        cm_show page_title: :name do
          tab :profile, '' do
            cm_section 'Demo Form details' do
              field :id
              field :name
              field :status, field_type: :tag, tag_class: STATUS_TAG_COLOR
              field :age, field_type: :integer
              field :price, field_type: :decimal, display_if: ->(demo_form) { demo_form.is_active? }
              field :currency_name
              field :tag_names
              field :category_names
              field :birth_date, field_type: :date, format: '%d-%m-%Y'
              field :last_login_at, field_type: :datetime, format: '%d-%m-%Y %H:%M:%S,%Z'
              field :description, field_type: :text
              field :is_featured
              field :full_name, field_type: :association, association_type: 'belongs_to', association_name: 'user'
              field :content, field_type: :rich_text
              field :image, field_type: :image
              field :documents, field_type: :attachment
              field :preference
              field :form_url, field_type: :link, link_text: 'View Form'
            end

            cm_section 'Active Section', display_if: ->(demo_form) { demo_form.is_active? } do
              field :is_active
            end
          end

          tab :constant_maps, 'constant_maps', display_if: ->(demo_form) { demo_form.is_active? } do
          end
        end

        cm_new page_title: 'Add Demo Form', page_description: 'Enter all details to add Demo Form' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :age, input_type: :integer
            form_field :price, input_type: :decimal
            form_field :currency_id, input_type: :single_select, helper_method: :select_options_for_currency
            form_field :tag_ids, input_type: :multi_select, helper_method: :select_options_for_tag
            form_field :category_ids, input_type: :checkbox_group, helper_method: :select_options_for_category
            form_field :birth_date, input_type: :date
            form_field :last_login_at, input_type: :date_time
            form_field :description, input_type: :text
            form_field :is_active, input_type: :switch
            form_field :is_featured, input_type: :check_box
            form_field :user_id, input_type: :radio_button_group, helper_method: :select_options_for_user
            form_field :content, input_type: :rich_text
            form_field :image, input_type: :single_file_upload
            form_field :documents, input_type: :multi_file_upload
            form_field :form_url
            form_field :preference, input_type: :radio_button, helper_method: :select_options_for_preference
            form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status
          end
        end

        cm_edit page_title: 'Edit Demo Form', page_description: 'Enter all details to edit Demo Form' do
          cm_section 'Details' do
            form_field :name, input_type: :string
            form_field :age, input_type: :integer
            form_field :price, input_type: :decimal
            form_field :currency_id, input_type: :single_select, helper_method: :select_options_for_currency
            form_field :tag_ids, input_type: :multi_select, helper_method: :select_options_for_tag
            form_field :category_ids, input_type: :checkbox_group, helper_method: :select_options_for_category
            form_field :birth_date, input_type: :date
            form_field :last_login_at, input_type: :date_time
            form_field :is_active, input_type: :switch
            form_field :is_featured, input_type: :check_box
            form_field :user_id, input_type: :radio_button_group, helper_method: :select_options_for_user
            form_field :content, input_type: :rich_text
            form_field :image, input_type: :single_file_upload
            form_field :documents, input_type: :multi_file_upload
            form_field :form_url
            form_field :preference, input_type: :radio_button, helper_method: :select_options_for_preference
            form_field :description, input_type: :text, display_if: ->(demo_form) { demo_form.is_active? }
            form_field :status, input_type: :single_select, helper_method: :select_options_for_demo_form_status
          end
        end
      end
    end
  end
end

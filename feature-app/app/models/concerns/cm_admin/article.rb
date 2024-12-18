module CmAdmin
  module Article
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions only: []
        set_icon 'fa fa-newspaper'

        cm_index do
          page_title 'Articles'

          filter %i[title content], :search, placeholder: 'Search'
          filter :published_at, :date, placeholder: 'Published At'
          filter :created_at, :date, placeholder: 'Created At'
          filter :updated_at, :date, placeholder: 'Updated At'

          sort_column :created_at
          sort_direction :desc

          column :title
          column :content
          column :published, field_type: :tag
          column :readed, field_type: :tag
          column :reviewed, field_type: :tag
          column :published_at, field_type: :date, format: '%d %b, %Y'
          column :created_at, field_type: :date, format: '%d %b, %Y'
          column :updated_at, field_type: :date, format: '%d %b, %Y', header: 'Last Updated At'
        end

        cm_show page_title: :title do
          tab :details, '' do
            cm_show_section 'Article Details' do
              field :title
              field :content
              field :category, label: 'Category'
              field :tags, label: 'Tag'
              field :published, field_type: :tag
              field :readed, field_type: :tag
              field :reviewed, field_type: :tag
              field :published_at, field_type: :date, format: '%d %b, %Y'
              field :image, field_type: :attachment, label: 'Attached File'
              field :docs, field_type: :attachment, label: 'Attached Files'
            end
            cm_show_section 'Log Details' do
              field :created_at, field_type: :date, format: '%d %b, %Y'
              field :updated_at, field_type: :date, format: '%d %b, %Y', label: 'Last Updated At'
            end
          end
        end

        cm_new page_title: 'Add Article', page_description: 'Enter all details to add Article' do
          cm_section 'Details' do
            form_field :title, input_type: :string
            form_field :content, input_type: :text
            form_field :category, input_type: :single_select, helper_method: :select_options_for_category,
                                   label: 'Category', placeholder: 'Select Category'
            form_field :published, input_type: :switch, label: 'Published'
            form_field :readed, input_type: :radio_button, helper_method: :yes_no_radio_options, label: 'Readed'
            form_field :reviewed, input_type: :check_box, helper_method: :yes_no_option, label: 'Reviewed'
            form_field :published_at, input_type: :date, label: 'Published At'
          end
          cm_section 'Attachments' do
            form_field :image, input_type: :single_file_upload, label: 'Image'
            form_field :docs, input_type: :multi_file_upload, label: 'Documents', html_attrs: { accept: '.pdf' }
          end
        end

        cm_edit page_title: 'Edit Article', page_description: 'Enter all details to edit Article' do
          cm_section 'Details' do
            form_field :title, input_type: :string
            form_field :content, input_type: :text
            form_field :category, input_type: :single_select, helper_method: :select_options_for_category,
                                   label: 'Category', placeholder: 'Select Category'
            form_field :published, input_type: :switch, label: 'Published'
            form_field :readed, input_type: :radio_button, helper_method: :yes_no_radio_options, label: 'Readed'
            form_field :reviewed, input_type: :check_box, helper_method: :yes_no_option, label: 'Reviewed'
            form_field :published_at, input_type: :date, label: 'Published At'
          end
          cm_section 'Attachments' do
            form_field :image, input_type: :single_file_upload, label: 'Image'
            form_field :docs, input_type: :multi_file_upload, label: 'Documents', html_attrs: { accept: '.pdf' }
          end
        end
      end
    end
  end
end

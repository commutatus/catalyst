# frozen_string_literal: true

module CmAdmin
  module CmPrompt
    extend ActiveSupport::Concern

    included do
      cm_admin do
        actions except: []
        set_display_name 'Prompt'
        set_icon 'fa-solid fa-wand-magic-sparkles'

        permit_additional_fields [category_ids: []]

        cm_index do
          page_title 'Prompts'

          filter %i[name slug], :search, placeholder: 'Search'
          filter :category_ids, :multi_select, helper_method: :select_options_for_cm_prompt_category,
                                               active_by_default: true

          sortable_columns [{ column: 'updated_at', display_name: 'Updated At', default: true, default_direction: 'desc' }]

          column :name
          column :slug
          column :category_names, header: 'Categories'
          column :updated_at, field_type: :date
        end

        cm_show page_title: :name do
          tab :profile, '' do
            cm_section 'Prompt Details' do
              field :name
              field :slug
              field :prompt
              field :category_names, label: 'Categories'
            end
            cm_section 'Log Details' do
              field :created_at, field_type: :date
              field :created_by_full_name, label: 'Created By'
              field :updated_at, field_type: :date
              field :updated_by_full_name, label: 'Updated By'
            end
          end
        end

        cm_new page_title: 'Add Prompt', page_description: 'Enter all details to add Prompt' do
          cm_section 'Prompt Details' do
            form_field :name, input_type: :string
            form_field :slug, input_type: :string,
                              helper_text: 'Enter a slug (e.g., prompt-name) to use as a slash command identifier like /prompt-name'
            form_field :prompt, input_type: :rich_text
            form_field :category_ids, input_type: :multi_select,
                                      helper_method: :select_options_for_cm_prompt_category,
                                      can_create_new_entity: { model: 'Constant' },
                                      placeholder: 'Select categories',
                                      label: 'Categories'
          end
        end

        cm_edit page_title: 'Edit Prompt', page_description: 'Enter all details to edit Prompt' do
          cm_section 'Prompt Details' do
            form_field :name, input_type: :string
            form_field :slug, input_type: :string,
                              helper_text: 'Enter a slug (e.g., prompt-name) to use as a slash command identifier like /prompt-name'
            form_field :prompt, input_type: :rich_text
            form_field :category_ids, input_type: :multi_select,
                                      helper_method: :select_options_for_cm_prompt_category,
                                      can_create_new_entity: { model: 'Constant' },
                                      placeholder: 'Select categories',
                                      label: 'Categories'
          end
        end
      end
    end
  end
end

module Catalyst::Admin::Translation
  extend ActiveSupport::Concern

  included do
    catalyst do
      actions only: %i[]
      icon_name "fa fa-file-upload"
      index do
        filter %i[id key], :search, placeholder: "ID, Key"
        filter :locale, :single_select,
          helper_method: :available_locales,
          placeholder: "Locale"

        column :id
        column :locale
        column :key
        column :value
      end

      show page_title: :id do
        tab :profile, "" do
          show_section "Import details" do
            field :id, label: "Import ID"
            field :locale
            field :key
            field :value
          end
        end
      end

      new page_title: "Add Locale", page_description: "Enter all detail to add locale" do
        section "Details" do
          form_field :locale, input_type: :single_select, helper_method: :available_locales,
            placeholder: "Select Locale"
          form_field :key, input_type: :string, placeholder: "Table column header or label name"
          form_field :value, input_type: :string, placeholder: "Enter Value"
        end
      end

      edit page_title: "Edit Locale", page_description: "Enter all detail to edit locale" do
        section "Details" do
          form_field :locale, input_type: :single_select, helper_method: :available_locales,
            placeholder: "Select Locale"
          form_field :key, input_type: :string, placeholder: "Table column header or label name"
          form_field :value, input_type: :string, placeholder: "Enter Value"
        end
      end
    end
  end
end

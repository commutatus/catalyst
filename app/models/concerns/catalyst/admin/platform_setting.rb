# frozen_string_literal: true

module Catalyst
  module Admin::PlatformSetting
    extend ActiveSupport::Concern

    included do
      catalyst do
        actions except: %i[new]
        display_name "Platform Setting"
        icon_name "fa-solid fa-gear"

        index do
          page_title "Platform Settings"

          filter %i[name], :search, placeholder: "Search"
          filter :category_id, :multi_select, helper_method: :select_options_for_setting_category,
            active_by_default: true

          sort column: "updated_at", display_name: "Updated At", default: true, default_direction: "desc"

          column :name, header: "Setting"
          column :description
          column :category_name, header: "Category"
          column :updated_at, field_type: :date
        end

        show page_title: :name do
          tab :profile, "" do
            section "Setting Details" do
              field :name, label: "Setting"
              field :slug
              field :description
              field :value
              field :file, field_type: :attachment, display_if: ->(record) { record.file.attached? }
              field :category_name, label: "Category"
            end
            section "Log Details" do
              field :created_at, field_type: :date
              field :created_by_name, label: "Created By"
              field :updated_at, field_type: :date
              field :updated_by_name, label: "Updated By"
            end
          end
        end

        edit page_title: "Edit Setting", page_description: "Enter all details to edit Setting" do
          section "Setting Details", dynamic_fields: lambda { |record, _|
            setting = ::Catalyst::PlatformSetting::DEFAULT_SETTINGS.find { |s| s[:name] == record.name }
            input_type = setting&.dig(:input_type) || :text

            form_field :description, input_type: :text
            field_options = {input_type:}
            if %i[single_select multi_select].include?(input_type)
              field_options[:helper_method] = :ct_platform_setting_value_options
            end
            form_field ::Catalyst::PlatformSetting::UPLOAD_FILE_TYPES.include?(input_type) ? :file : :value, **field_options
          }
        end
      end
    end
  end
end

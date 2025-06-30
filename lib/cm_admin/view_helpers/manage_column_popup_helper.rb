module CmAdmin
  module ViewHelpers
    module ManageColumnPopupHelper
      include FormFieldHelper

      def manage_column_pop_up(klass)
        tag.div class: 'modal fade form-modal manage-column-modal', id: 'columnActionModal', role: 'dialog' do
          tag.div class: 'modal-dialog modal-dialog-scrollable', role: 'document' do
            tag.div class: 'modal-content' do
              tag.div do
                concat manage_column_header
                concat manage_column_body(klass)
              end
            end
          end
        end
      end

      def manage_column_header
        tag.div class: 'modal-header' do
          concat tag.h5 'Manage columns', class: 'modal-title fw-medium'
          concat tag.button type: 'button', class: 'btn-close', data: { bs_dismiss: 'modal' }, aria: { label: 'Close' }
        end
      end

      def manage_column_body(klass)
        form_for(ManagedColumn.new, url: cm_admin.send("cm_manage_column_#{@model.name.underscore}_path"), method: :post, html: { class: "managed-column-form" } ) do |form_obj|
          concat form_obj.hidden_field :table_name, value: @model.ar_model.table_name
          concat form_obj.hidden_field :associated_table_name, value: @associated_model&.ar_model&.table_name
          concat body_detail(form_obj, klass)
          concat manage_column_footer(form_obj)
        end
      end

      def body_detail(form_obj, klass)
        tag.div class: 'modal-body' do
          tag.div class: 'manage-columns-content options-wrapper' do
            if @associated_model.present?
              managed_column = ManagedColumn.where(user_id: Current.user.id, table_name: @associated_model.ar_model.table_name, associated_table_name: @model.ar_model.table_name).first
            else
              managed_column = ManagedColumn.where(user_id: Current.user.id, table_name: @model.ar_model.table_name).first
            end
            search_columns(form_obj)
            selected_columns(form_obj, managed_column)
            unselected_columns(form_obj, managed_column)
          end
        end
      end

      def manage_column_body_list(column_name, form_obj, managed_column, index, input_name_attr)
        tag.div class: "column-item #{index == 0 && input_name_attr == 'enabled_columns' ? 'disabled-item' : ''}" do
          concat(content_tag(:div, class: 'column-item__drag-and-name') do
            concat manage_column_dragger(column_name.field_name, index)
            concat manage_column_item_name(column_name)
          end)
          concat manage_column_item_pointer(column_name, form_obj, managed_column, input_name_attr)
        end
      end

      def manage_column_dragger(default_column_name, index)
        return if default_column_name == :id
        tag.div class: "#{index == 0 ? 'fixed' : 'dragger'} dragger-bar" do
          tag.i class: 'fa-solid fa-grip-dots-vertical'
        end
      end

      def manage_column_item_name(column_name)
        tag.div class: 'column-name' do
          tag.p column_name.header.titleize
        end
      end

      def manage_column_item_pointer(column_name, form_obj, managed_column, input_name_attr)
        tag.div class: "column-item__action form-check form-switch #{'pointer' if column_name.field_name != :id}" do
          concat form_obj.check_box input_name_attr, { class: 'field-control form-check-input hidden', role: 'switch', multiple: true, checked: true, name: "managed_column[#{input_name_attr}][]" }, column_name.field_name, nil
          concat form_obj.check_box 'managed_columns', { class: "field-control form-check-input", role: 'switch', multiple: true, checked: (input_name_attr == 'enabled_columns'), data: { behaviour: 'manage-column-checkbox' } }, column_name.field_name, nil
        end
      end

      def manage_column_footer(form_obj)
        concat(content_tag(:div, class: 'modal-footer') do
          concat tag.button 'Close', class: 'btn-secondary', data: {bs_dismiss: 'modal'}
          concat form_obj.submit 'Save', class: 'btn-cta', data: {form_class: "cm_#{form_obj.object.class.name.downcase}_form"}
        end)
        return
      end

      def search_columns(form_obj)
        concat (tag.div class: 'search-input-wrapper' do
          concat(content_tag(:div, class: 'input-group input-group-sm') do
            concat(content_tag(:span, class: 'input-group-text') do
              tag.i class: 'fa fa-search'
            end)
            concat tag.input type: 'text', class: 'form-control search-column', placeholder: 'Search columns', name: 'search_column', id: 'manage-column-search'
          end)
        end)
      end

      def selected_columns(form_obj, managed_column)
        concat (tag.div class: 'selected-columns-wrapper columns-list-wrapper' do
          concat (tag.div class: 'list-heading' do
            'Shown'
          end)
          concat (tag.div class: 'selected-columns-list' do
            @selected_columns.each_with_index do |column_name, index|
              concat manage_column_body_list(column_name, form_obj, managed_column, index, 'enabled_columns')
            end
          end)
        end)
      end

      def unselected_columns(form_obj, managed_column)
        concat (tag.div class: "hidden-columns-wrapper columns-list-wrapper #{@hidden_columns.empty? ? 'hidden' : ''}" do
          concat (tag.div class: 'list-heading' do
            'Hidden'
          end)
          concat (tag.div class: 'hidden-columns-list' do
            @hidden_columns.each_with_index do |column_name, index|
              concat manage_column_body_list(column_name, form_obj, managed_column, index, 'hidden_columns')
            end
          end)
        end)
      end
    end
  end
end

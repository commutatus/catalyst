module CmAdmin
  module ViewHelpers
    module IndexPreferencePopupHelper
      include FormFieldHelper

      def cm_index_preference_pop_up(klass)
        tag.div class: 'modal fade form-modal manage-column-modal', id: 'columnActionModal', role: 'dialog' do
          tag.div class: 'modal-dialog modal-dialog-scrollable', role: 'document' do
            tag.div class: 'modal-content' do
              tag.div do
                concat index_preference_header
                concat index_preference_body(klass)
              end
            end
          end
        end
      end

      def index_preference_header
        tag.div class: 'modal-header' do
          concat tag.h5 'Manage Columns', class: 'modal-title fw-medium'
          concat tag.button type: 'button', class: 'btn-close', data: { bs_dismiss: 'modal' }, aria: { label: 'Close' }
        end
      end

      def index_preference_body(klass)
        form_for(CmIndexPreference.new, url: cm_admin.send("cm_index_preference_#{@model.name.underscore}_path"), method: :post,
                                      html: { class: "managed-column-form cm_index_preference_form" }) do |form_obj|
          concat form_obj.hidden_field :ar_model_name, value: @associated_model.present? ? @associated_model&.name : @model.name
          concat form_obj.hidden_field :associated_ar_model_name, value: @associated_model.present? ? @model.name : nil
          concat body_detail(form_obj, klass)
          concat index_preference_footer(form_obj)
        end
      end

      def body_detail(form_obj, klass)
        tag.div class: 'modal-body' do
          tag.div class: 'manage-columns-content', data: { section: "cm-index-preference-items-wrapper" } do
            if @associated_model.present?
              index_preference = CmIndexPreference.where(user_id: Current.user.id, ar_model_name: @associated_model.name, 
associated_ar_model_name: @model.name).first
            else
              index_preference = CmIndexPreference.where(user_id: Current.user.id, ar_model_name: @model.name).first
            end
            search_columns(form_obj)
            selected_columns(form_obj, index_preference)
            unselected_columns(form_obj, index_preference)
          end
        end
      end

      def index_preference_body_list(column, form_obj, index_preference, index, input_name_attr)
        tag.div class: "column-item #{index == 0 && input_name_attr == 'visible_columns' ? 'disabled-item' : ''}",
                                data: { section: 'cm-index-preference-item' } do
          concat(content_tag(:div, class: 'column-item__drag-and-name') do
            concat index_preference_dragger(index)
            concat index_preference_item_name(column)
          end)
          concat index_preference_item_pointer(column, form_obj, index_preference, input_name_attr)
        end
      end

      def index_preference_dragger(index)
        tag.div class: "#{index == 0 ? 'fixed' : 'dragger'} dragger-bar" do
          tag.i class: 'fa-solid fa-grip-dots-vertical'
        end
      end

      def index_preference_item_name(column)
        tag.div class: 'column-name', data: { section: 'cm-index-preference-item-name' } do
          tag.p column.header
        end
      end

      def index_preference_item_pointer(column, form_obj, index_preference, input_name_attr)
        tag.div class: "column-item__action form-check form-switch" do
          concat form_obj.check_box input_name_attr, { class: 'field-control form-check-input hidden', role: 'switch', multiple: true, checked: true, name: "cm_index_preference[#{input_name_attr}][]" }, column.field_name, nil
          concat form_obj.check_box 'manage_columns', { class: "field-control form-check-input #{'pointer' if column.field_name != :id}", role: 'switch', multiple: true, checked: (input_name_attr == 'visible_columns'), data: { behaviour: 'manage-column-checkbox' } }, column.field_name, nil
        end
      end

      def index_preference_footer(form_obj)
        concat(content_tag(:div, class: 'modal-footer') do
          concat tag.button 'Close', class: 'btn-secondary', data: { bs_dismiss: 'modal' }
          concat tag.button 'Reset', type: 'button', class: 'btn-danger',
                                     data: {
                                       behaviour: 'reset-index-preference',
                                       url: cm_admin.send("cm_reset_index_preference_#{@model.name.underscore}_path"),
                                       ar_model_name: @associated_model.present? ? @associated_model.name : @model.name,
                                       associated_ar_model_name: @associated_model.present? ? @model.name : nil
                                     }
          concat(button_tag(type: 'button', class: 'btn-loading visually-hidden', data: { behaviour: 'index_preference_reset_spinner' }, disabled: true) do
            concat content_tag(:span, '', class: 'spinner-border spinner-border-sm', role: 'status')
            concat ' Resetting...'
          end)
          concat form_obj.submit 'Save', class: 'btn-cta', data: { behaviour: 'form_submit', form_class: "cm_index_preference_form" }
          concat(button_tag(type: 'button', class: 'btn-loading visually-hidden', data: { behaviour: 'form_submit_spinner' }, disabled: true) do
            concat content_tag(:span, '', class: 'spinner-border spinner-border-sm', role: 'status')
            concat ' Submitting...'
          end)
        end)
        nil
      end

      def search_columns(form_obj)
        concat (tag.div class: 'search-input-wrapper' do
          concat (content_tag(:div, class: 'input-group input-group-sm') do
            concat (content_tag(:span, class: 'input-group-text') do
              tag.i class: 'fa fa-search'
            end)
            concat tag.input type: 'text', class: 'form-control search-column', placeholder: 'Search columns', name: 'search_column', 
id: 'manage-column-search'
          end)
        end)
      end

      def selected_columns(form_obj, index_preference)
        concat (tag.div class: 'visible-columns-wrapper columns-list-wrapper' do
          concat (tag.div class: 'list-heading' do
            'Shown'
          end)
          concat (tag.div class: 'visible-columns-list' do
            @selected_columns.each_with_index do |column, index|
              next unless column.display_if.call(form_obj.object) && column.viewable

              concat index_preference_body_list(column, form_obj, index_preference, index, 'visible_columns')
            end
          end)
        end)
      end

      def unselected_columns(form_obj, index_preference)
        concat (tag.div class: "hidden-columns-wrapper columns-list-wrapper #{@hidden_columns.empty? ? 'hidden' : ''}" do
          concat (tag.div class: 'list-heading' do
            'Hidden'
          end)
          concat (tag.div class: 'hidden-columns-list' do
            @hidden_columns.each_with_index do |column, index|
              next unless column.display_if.call(form_obj.object)

              concat index_preference_body_list(column, form_obj, index_preference, index, 'hidden_columns')
            end
          end)
        end)
      end
    end
  end
end

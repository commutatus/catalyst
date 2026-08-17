module CmAdmin
  module ViewHelpers
    module IndexPreferencePopupHelper
      include FormFieldHelper

      def cm_index_preference_pop_up(klass)
        tag.div class: 'modal fade form-modal manage-column-modal', id: 'columnActionModal', role: 'dialog',
                data: { controller: 'index-preference' } do
          tag.div class: 'modal-dialog modal-dialog-scrollable', role: 'document' do
            tag.div class: 'modal-content' do
              tag.div do
                concat index_preference_header
                concat index_preference_manage_view(klass)
                concat index_preference_confirmation_view
              end
            end
          end
        end
      end

      def index_preference_header
        tag.div class: 'modal-header' do
          concat tag.h5 'Manage Columns', class: 'modal-title fw-medium', data: { section: 'cm-index-preference-manage-title' }
          concat tag.h5 'Reset to Default?', class: 'modal-title fw-medium hidden', data: { section: 'cm-index-preference-confirm-title' }
          concat tag.button type: 'button', class: 'btn-close', data: { bs_dismiss: 'modal' }, aria: { label: 'Close' }
        end
      end

      def index_preference_manage_view(klass)
        content_tag(:div, class: 'manage-columns-view', data: { section: 'cm-index-preference-manage-view' }) do
          form_for(CmIndexPreference.new,
                   url: cm_admin.send("cm_index_preference_#{@model.name.underscore}_path"),
                   method: :post,
                   html: { class: "managed-column-form cm_index_preference_form", data: { controller: "form-validation" } }) do |form_obj|
            index_preference = current_cm_index_preference
            concat form_obj.hidden_field :ar_model_name, value: @associated_model.present? ? @associated_model&.name : @model.name
            concat form_obj.hidden_field :associated_ar_model_name, value: @associated_model.present? ? @model.name : nil
            concat body_detail(form_obj, klass, index_preference)
            concat index_preference_footer(form_obj, index_preference)
          end
        end
      end

      def index_preference_confirmation_view
        content_tag(:div, class: 'reset-confirmation-view hidden', data: { section: 'cm-index-preference-confirm-view' }) do
          form_for(CmIndexPreference.new,
                   url: cm_admin.send("reset_cm_index_preference_#{@model.name.underscore}_path"),
                   method: :post,
                   html: { class: "reset-column-form" }) do |form_obj|
            concat form_obj.hidden_field :ar_model_name, value: @associated_model.present? ? @associated_model&.name : @model.name
            concat form_obj.hidden_field :associated_ar_model_name, value: @associated_model.present? ? @model.name : nil
            concat reset_confirmation_body
            concat reset_confirmation_footer(form_obj)
          end
        end
      end

      def body_detail(form_obj, _klass, index_preference)
        tag.div class: 'modal-body' do
          tag.div class: 'manage-columns-content', data: { section: "cm-index-preference-items-wrapper" } do
            search_columns(form_obj)
            selected_columns(form_obj, index_preference)
            unselected_columns(form_obj, index_preference)
          end
        end
      end

      def current_cm_index_preference
        if @associated_model.present?
          CmIndexPreference.find_by(user_id: Current.user.id, ar_model_name: @model.name,
                                    associated_ar_model_name: @associated_model.name)
        else
          CmIndexPreference.find_by(user_id: Current.user.id, ar_model_name: @model.name)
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
          concat form_obj.check_box input_name_attr,
                                    { class: 'field-control form-check-input hidden', role: 'switch', multiple: true, checked: true, name: "cm_index_preference[#{input_name_attr}][]" }, column.field_name, nil
          concat form_obj.check_box 'manage_columns',
                                    { class: "field-control form-check-input #{if column.field_name != :id
                                                                                 'pointer'
                                                                               end}", role: 'switch', multiple: true, checked: (input_name_attr == 'visible_columns'), data: { behaviour: 'manage-column-checkbox' } }, column.field_name, nil
        end
      end

      def index_preference_footer(form_obj, index_preference)
        concat(content_tag(:div, class: 'modal-footer') do
          if index_preference.present?
            concat tag.button 'Reset to Default',
                              type: 'button',
                              class: 'btn-secondary me-auto',
                              data: { behaviour: 'reset-index-preference' }
          end
          concat tag.button 'Close', class: 'btn-secondary', data: { bs_dismiss: 'modal' }
          concat form_obj.submit 'Save', class: 'btn-cta', data: { behaviour: 'form_submit', form_class: "cm_index_preference_form" }
          concat(button_tag(type: 'button', class: 'btn-loading visually-hidden', data: { behaviour: 'form_submit_spinner' }, disabled: true) do
            concat content_tag(:span, '', class: 'spinner-border spinner-border-sm', role: 'status')
            concat ' Submitting...'
          end)
        end)
        nil
      end

      def reset_confirmation_body
        tag.div class: 'modal-body' do
          tag.div class: 'reset-confirmation-content' do
            concat tag.p 'Are you sure you want to reset the column configuration to default?'
            concat tag.p('This will remove your saved column preferences, restore the original layout, and reset the selected record count to their default values for this table alone.',
                         class: 'text-muted')
          end
        end
      end

      def reset_confirmation_footer(form_obj)
        concat(content_tag(:div, class: 'modal-footer') do
          concat tag.button 'Cancel', type: 'button', class: 'btn-secondary', data: { behaviour: 'cancel-reset-index-preference' }
          concat form_obj.submit 'Confirm Reset', class: 'btn-cta', data: { behaviour: 'confirm-reset-index-preference' }
        end)
        nil
      end

      def search_columns(form_obj)
        concat(tag.div(class: 'search-input-wrapper') do
          concat(content_tag(:div, class: 'input-group input-group-sm') do
            concat(content_tag(:span, class: 'input-group-text') do
              tag.i class: 'fa fa-search'
            end)
            concat tag.input type: 'text', class: 'form-control search-column', placeholder: 'Search columns', name: 'search_column',
                             id: 'manage-column-search'
          end)
        end)
      end

      def selected_columns(form_obj, index_preference)
        concat(tag.div(class: 'visible-columns-wrapper columns-list-wrapper') do
          concat(tag.div(class: 'list-heading') do
            'Shown'
          end)
          concat(tag.div(class: 'visible-columns-list') do
            @selected_columns.each_with_index do |column, index|
              next unless column.display_if.call(form_obj.object) && column.viewable

              concat index_preference_body_list(column, form_obj, index_preference, index, 'visible_columns')
            end
          end)
        end)
      end

      def unselected_columns(form_obj, index_preference)
        concat(tag.div(class: "hidden-columns-wrapper columns-list-wrapper #{@hidden_columns.empty? ? 'hidden' : ''}") do
          concat(tag.div(class: 'list-heading') do
            'Hidden'
          end)
          concat(tag.div(class: 'hidden-columns-list') do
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

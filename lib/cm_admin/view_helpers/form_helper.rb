require_relative 'form_field_helper'
require 'cgi'
require 'uri'

module CmAdmin
  module ViewHelpers
    module FormHelper
      include FormFieldHelper
      REJECTABLE = %w[id created_at updated_at].freeze
      attr_accessor :is_drawer_form

      def generate_form(resource, cm_model, is_drawer_form: false, submit_button_text: 'Submit')
        @has_post_custom_action = CmAdmin::Models::CustomAction.find_by(@model, name: "#{cm_model.current_action.name}_update")&.verb&.to_sym == :post
        unless @has_post_custom_action
          @has_get_custom_action = CmAdmin::Models::CustomAction.find_by(@model,
                                                                         name: cm_model.current_action.parent.to_s)&.verb&.to_sym == :get
        end
        if cm_model.current_action.name == 'import'
          action = :import
          method = :post
        elsif resource.new_record?
          action = :new
          method = :post
        elsif @has_get_custom_action || @has_post_custom_action
          action = @has_post_custom_action ? cm_model.current_action.name.to_sym : cm_model.current_action.parent.to_sym
          cm_model.current_action = CmAdmin::Models::CustomAction.find_by(@model, name: action.to_s)
          method = :post
          resource = cm_model.ar_model.new if cm_model.current_action.route_type == "collection"
        else
          action = :edit
          method = :patch
        end
        @is_drawer_form = is_drawer_form
        @submit_button_text = submit_button_text
        @progressive_form = cm_model.current_action.steps.present?
        if @progressive_form
          @current_step_index = progressive_step_index(cm_model.current_action)
          @current_step = cm_model.current_action.steps[@current_step_index]
          @is_last_progressive_step = (@current_step_index + 1) >= cm_model.current_action.steps.size
          return form_with_mentioned_fields(resource, @current_step.entities, method, cm_model.current_action, progressive: true)
        end

        return form_with_all_fields(resource, method) if cm_model.available_fields[action].empty?

        form_with_mentioned_fields(resource, cm_model.available_fields[action], method, cm_model.current_action)
      end

      def form_with_all_fields(resource, method)
        columns = resource.class.columns.dup
        table_name = resource.model_name.collection
        columns.reject! { |i| REJECTABLE.include?(i.name) }
        url = CmAdmin::Engine.mount_path + "/#{table_name}/#{resource.id}"
        section = CmAdmin::Models::Section.new(nil, @model&.current_action, @model, nil, nil, nil)
        columns.each do |column|
          form_field_obj = CmAdmin::Models::FormField.new(column.name.to_sym, nil, ar_model: resource.class)
          section.section_fields << { type: :field, object: form_field_obj }
        end
        set_form_with_sections(resource, [section], url, method)
      end

      def progressive_step_index(action)
        requested_step = params[:step].to_i
        return 0 if requested_step.negative? || requested_step >= action.steps.length

        requested_step
      end

      def progressive_stepper(action)
        has_errors = @ar_object&.errors&.any?
        content_tag(:div, class: 'cm-form-stepper-wrapper') do
          if @progressive_form_progress
            concat content_tag(:div, nil, class: 'cm-form-stepper__progress-bar',
                                         style: "width: #{@progressive_form_progress}%",
                                         data: { progress: @progressive_form_progress })
          end
          concat(content_tag(:ol, class: "cm-form-stepper #{has_errors ? 'has-errors' : ''}") do
            action.steps.each_with_index do |step, index|
              status = if index == @current_step_index
                         has_errors ? 'active error' : 'active'
                       else
                         (index < @current_step_index ? 'completed' : 'upcoming')
                       end
              concat(content_tag(:li, class: "cm-form-stepper__item #{status}") do
                indicator_content = if status == 'completed'
                                      content_tag(:i, '', class: 'fa fa-check')
                                    elsif status.include?('error')
                                      content_tag(:i, '', class: 'fa fa-exclamation')
                                    else
                                      (index + 1).to_s
                                    end
                concat content_tag(:span, indicator_content, class: 'cm-form-stepper__indicator')
                concat content_tag(:span, step.name, class: 'cm-form-stepper__label')
              end)
            end
          end)
        end
      end

      def form_with_mentioned_fields(resource, entities, method, action = nil, progressive: false)
        table_name = resource.model_name.collection
        if @model.current_action.name == 'import'
          model_table_name = @model.name.underscore.pluralize
          url = if action.route_type == :member && resource.associated_model_id.present?
                  CmAdmin::Engine.mount_path + "/#{model_table_name}/#{resource.associated_model_id}/import"
                else
                  CmAdmin::Engine.mount_path + "/#{model_table_name}/import"
                end
        elsif action.display_type == :form_page
          path = action.path.gsub(':id', resource.id.to_s)
          url = CmAdmin::Engine.mount_path + "/#{table_name}/#{path}"
        else
          url = CmAdmin::Engine.mount_path + "/#{table_name}/#{resource.id}"
        end
        set_form_with_sections(resource, entities, url, method, progressive: progressive, action: action)
      end

      def split_form_into_section(resource, form_obj, entities, is_modal_form: false)
        content_tag :div, class: "form-section-container #{is_modal_form ? 'cm-modal-form' : ''}" do
          entities&.each do |entity|
            if entity.instance_of?(CmAdmin::Models::Row)
              concat create_rows(resource, form_obj, entity)
            elsif entity.instance_of?(CmAdmin::Models::Section)
              next unless call_display_if(entity.display_if, form_obj.object, params)

              concat(content_tag(:div, class: 'row', **entity.html_attrs) do
                concat create_sections(resource, form_obj, entity)
              end)
            end
          end
        end
      end

      def create_rows(resource, form_obj, row)
        content_tag :div, class: 'row', **row.html_attrs do
          row.sections.each do |section|
            next unless call_display_if(section.display_if, form_obj.object, params)

            concat create_sections(resource, form_obj, section)
          end
        end
      end

      def create_sections(resource, form_obj, section)
        content_tag :div, class: "#{section.col_size ? "col-#{section.col_size}" : 'col'} form-container" do
          return render partial: section.partial, locals: { form_obj: } if section.partial

          translated_section_name = I18n.t(section.section_name, default: section.section_name)
          concat content_tag(:p, translated_section_name, class: 'form-title') if section.section_name.present? && !section.parent_section.present?
          concat set_form_for_fields(resource, form_obj, section)
        end
      end

      def create_row_inside_section(resource, form_obj, rows)
        rows.each do |row|
          concat(content_tag(:div, class: 'row', **row.html_attrs) do
            row.row_fields.each do |field|
              if field.is_a?(CmAdmin::Models::Section)
                concat set_nested_section_form_fields(resource, form_obj, Array(field))
              else
                concat set_form_field(resource, form_obj, field)
              end
            end
          end)
        end
        nil
      end

      def set_form_for_fields(resource, form_obj, section)
        if section.dynamic_fields.present?
          section.section_fields = []
          associated_record = params['associated_class']&.classify&.constantize&.find_by(id: params['associated_id'])
          section.instance_exec(form_obj.object, associated_record, &section.dynamic_fields)
        end

        content_tag(:div, class: "form-container__inner #{section.parent_section.present? ? 'nested_section' : ''} #{section.html_attrs[:class]}",
                          **section.html_attrs.except(:class)) do
          concat content_tag(:h6, section.section_name, class: 'nested-form-title') if section.parent_section.present?
          concat create_row_inside_section(resource, form_obj, section.rows) if section.rows.present?
          concat set_all_fields_in_order(resource, form_obj, section.section_fields)
        end
      end

      def set_all_fields_in_order(resource, form_obj, all_fields)
        all_fields.each do |field_item|
          case field_item[:type]
          when :field
            concat(content_tag(:div, class: 'row') do
              concat set_form_field(resource, form_obj, field_item[:object])
            end)
          when :nested_field
            assoc_name = field_item[:object].field_name
            concat(nested_fields_for(form: form_obj, association: assoc_name, nested_table_field: field_item[:object],
                                     options: { uniq_no: Random.rand(10_000) }))
          when :nested_section
            concat create_sections(resource, form_obj, field_item[:object])
          end
        end
        nil
      end

      def set_form_fields(resource, form_obj, fields)
        fields.each do |field|
          concat(content_tag(:div, class: 'row') do
            concat set_form_field(resource, form_obj, field)
          end)
        end
        nil
      end

      def set_form_field(resource, form_obj, field)
        return unless call_display_if(field.display_if, form_obj.object, params)
        return create_alerts([field], form_obj.object) if field.is_a?(CmAdmin::Models::Alert)

        is_required = is_field_presence_validated?(form_obj, field)

        content_tag(:div, class: field.col_size ? "col-#{field.col_size}" : 'col') do
          if field.input_type.eql?(:hidden)
            concat input_field_for_column(form_obj, field, is_required:)
          else
            concat(content_tag(:div, class: "form-field #{field.disabled.call(form_obj.object) ? 'disabled' : ''}") do
              concat set_form_label(field, form_obj, is_required)
              concat input_field_for_column(form_obj, field, is_required:)
              concat tag.small field.helper_text, class: 'form-text text-muted' if field.helper_text.present?
              if resource.errors[field.field_name].present?
                error_message = resource.errors[field.field_name].first
                concat(tag.div("#{field.label} #{error_message}".html_safe, class: 'invalid-feedback'))
              end
            end)
          end
        end
      end

      def set_form_label(field, form_obj, is_required)
        return unless field.label && %i[check_box switch].exclude?(field.input_type)

        translated_label = I18n.t(field.label, default: field.label)
        content_tag(:div, class: 'd-flex') do
          concat form_obj.label field.label.underscore, translated_label, class: "field-label #{is_required ? 'required-label' : ''}"
          concat set_label_link(field)
          concat set_drawer_form_button(field, form_obj)
        end
      end

      def set_label_link(field)
        return unless field.label_link.is_a?(Hash)

        link_options = field.label_link
        url = link_options[:url]
        return if url.blank?

        text = link_options[:text] || 'Download'
        icon = link_options[:icon]
        filename = begin
          uri_path = URI.parse(url).path
          File.basename(uri_path.presence || url).presence || File.basename(url)
        rescue URI::InvalidURIError
          File.basename(url)
        end
        custom_html_attrs = link_options[:html_attrs] || {}
        html_attrs = { download: filename }.merge(custom_html_attrs)
        html_attrs[:class] = ['label-link btn-link', custom_html_attrs[:class]].compact.join(' ')
        html_attrs[:target] = '_blank' unless html_attrs.key?(:target)
        html_attrs[:rel] = 'noopener' if html_attrs[:target] == '_blank' && !html_attrs.key?(:rel)

        link_to(url, html_attrs) do
          concat content_tag(:i, '', class: icon) if icon.present?
          concat content_tag(:span, text)
        end
      end

      def set_drawer_form_button(field, form_obj)
        model_name = find_model_name(form_obj, field)
        ar_object = model_name.constantize.new if model_name.present?
        return unless %w[single_select multi_select].include?(field.input_type.to_s) && model_name.present? && has_valid_policy(ar_object, 'new')

        entity_formatted_name = drawer_entity_name(field, model_name)
        drawer_fetch_url = build_drawer_fetch_url(form_obj, field, model_name)
        tag.div "New #{entity_formatted_name}", class: 'drawer-btn', data: { behaviour: 'offcanvas', drawer_fetch_url: }
      end

      def set_nested_section_form_fields(resource, form_obj, nested_sections)
        return if nested_sections.blank?

        nested_sections.each do |nested_section|
          next unless call_display_if(nested_section.display_if, form_obj.object, params)

          concat create_sections(resource, form_obj, nested_section)
        end
        nil
      end

      def set_nested_form_fields(form_obj, section)
        content_tag(:div) do
          section.nested_table_fields.each do |nested_table_field|
            assoc_name = nested_table_field.field_name
            concat(nested_fields_for(form: form_obj, association: assoc_name, nested_table_field: nested_table_field, uniq_no: Random.rand(10_000)))
          end
        end
      end

      def set_form_with_sections(resource, entities, url, method, progressive: false, action: nil)
        url_with_query_params = extract_query_params(url)

        controller_name = 'fields'
        if defined?(::CmSupportTicket) && resource.is_a?(::CmSupportTicket) && resource.new_record?
          controller_name = "#{controller_name} support-ticket"
        end

        form_for(resource, url: url_with_query_params || url, method:, html: { class: "cm_#{resource.class.name.downcase}_form" },
                           data: { is_drawer_form: @is_drawer_form, controller: controller_name }) do |form_obj|
          concat form_obj.text_field 'referrer', class: 'normal-input', hidden: true, value: params[:referrer], name: 'referrer' if params[:referrer]
          if params[:polymorphic_name].present?
            concat form_obj.text_field "#{params[:polymorphic_name]}_type", class: 'normal-input', hidden: true,
                                                                            value: params[:associated_class].classify
            concat form_obj.text_field "#{params[:polymorphic_name]}_id", class: 'normal-input', hidden: true, value: params[:associated_id]
          elsif params[:associated_class] && params[:associated_id]
            field_name = params[:foreign_key].presence || "#{params[:associated_class]}_id"
            concat form_obj.text_field field_name, class: 'normal-input', hidden: true, value: params[:associated_id]
          end

          concat progressive_stepper(action) if progressive
          concat split_form_into_section(resource, form_obj, entities)
          concat(content_tag(:div, class: 'form-submit-button-container') do
            # Hidden field to store the commit action
            concat form_obj.hidden_field :commit_action, value: 'submit', id: 'commit_action_field', name: 'commit_action'
            show_dropdown = @model&.current_action&.name != 'import'

            if progressive
              concat form_obj.hidden_field :step, value: @current_step_index, name: 'step'
              concat form_obj.submit 'Back', name: 'wizard_action_back', class: 'btn-secondary' if @current_step_index.positive?
              button_label = @is_last_progressive_step ? @submit_button_text : 'Next'
              concat form_obj.submit button_label, name: 'wizard_action_next', class: 'btn-cta'
            else
              concat(content_tag(:div, class: 'btn-group dropup') do
                concat form_obj.submit @submit_button_text, class: 'btn-cta',
                                                            data: { behaviour: 'form_submit', form_class: "cm_#{form_obj.object.class.name.downcase}_form", commit_action: 'submit' }
                if show_dropdown
                  concat(content_tag(:button, class: 'btn btn-cta dropdown-toggle dropdown-toggle-split', type: 'button',
                                              data: { bs_toggle: 'dropdown' }, aria: { expanded: 'false' }) do
                    content_tag(:span, 'Toggle Dropdown', class: 'visually-hidden')
                  end)
                  concat(content_tag(:ul, class: 'dropdown-menu table-action-dropdown') do
                    if form_obj.object.persisted?
                      concat(content_tag(:li) do
                        concat form_obj.submit 'Submit and continue', type: 'button', class: 'btn-transparent popup-option',
                                                                      data: { behaviour: 'form_submit', form_class: "cm_#{form_obj.object.class.name.downcase}_form", commit_action: 'save_and_continue' }
                      end)
                    end
                    if form_obj.object.new_record?
                      concat(content_tag(:li) do
                        concat form_obj.submit 'Submit and add another', type: 'button', class: 'btn-transparent popup-option',
                                                                         data: { behaviour: 'form_submit', form_class: "cm_#{form_obj.object.class.name.downcase}_form", commit_action: 'submit_and_add_another' }
                      end)
                    end
                  end)
                end
              end)
            end
            concat(button_tag(type: 'button', class: 'btn-loading visually-hidden', data: { behaviour: 'form_submit_spinner' }, disabled: true) do
              concat content_tag(:span, '', class: 'spinner-border spinner-border-sm', role: 'status')
              concat ' Submitting...' unless @is_drawer_form
            end)
            concat button_tag 'Discard', class: 'btn-secondary discard-form', data: { behaviour: 'discard_form' } unless @is_drawer_form
          end)
        end
      end

      def extract_query_params(url)
        query_params = {}
        return unless params[:polymorphic_name].present? || (params[:associated_id].present? && params[:associated_class].present?)

        query_params[:polymorphic_name] = params[:polymorphic_name]
        query_params[:associated_id] = params[:associated_id]
        query_params[:associated_class] = params[:associated_class]
        query_params[:referrer] = params[:referrer] if params[:referrer].present?

        "#{url}?#{query_params.to_query}" unless query_params.empty?
      end

      def is_field_presence_validated?(form_obj, field)
        associated_field = form_obj.object.class.reflect_on_all_associations(:belongs_to).reject do |association|
          association.options[:optional] || "#{association.name}_id" != field.field_name.to_s
        end
        form_obj.object._validators[field.field_name].map(&:kind).include?(:presence) || associated_field.present? || field.is_required
      end

      def nested_field_presence_validated?(assoc_name, field)
        reflection = @ar_object.class.reflect_on_association(assoc_name)
        return field.is_required unless reflection&.klass

        validators = reflection.klass._validators[field.field_name] || []
        has_presence_validator = validators.map(&:kind).include?(:presence)

        has_presence_validator || field.is_required
      end

      def find_model_name(form_obj, field)
        return unless field.can_create_new_entity.presence
        return field.can_create_new_entity[:model] if field.can_create_new_entity.is_a?(Hash) && field.can_create_new_entity[:model].present?

        associated_field = form_obj.object.class.reflect_on_all_associations(:belongs_to).find do |association|
          "#{association.name}_id" == field.field_name.to_s
        end
        associated_field&.klass&.name
      end

      def drawer_entity_name(field, model_name)
        return if model_name.blank?

        if field.can_create_new_entity.is_a?(Hash) && field.can_create_new_entity[:display_name].present?
          field.can_create_new_entity[:display_name]
        else
          CmAdmin::Model.find_by(name: model_name)&.formatted_name
        end
      end

      def build_drawer_fetch_url(form_obj, field, model_name)
        field_id = form_obj.field_id(field.field_name.to_sym)
        "#{CmAdmin::Engine.mount_path}/#{model_name.tableize}/fetch_drawer?from_field_id=#{field_id}&field_name=#{field.field_name}"
      end
    end
  end
end

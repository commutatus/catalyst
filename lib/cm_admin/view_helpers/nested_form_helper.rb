module NestedFormHelper
  def nested_fields_for(form:, association:, nested_table_field:, options: {})
    reflection = form.object._reflections.with_indifferent_access[association]
    table_name = reflection&.name || association
    wrapper_class = options[:wrapper_class] || "nested-fields"
    animate = options[:animate].nil? || options[:animate]
    uniq_no = options[:uniq_no] || Random.rand(10_000)
    show_existing = options[:show_existing].nil? || options[:show_existing]

    content_tag :div,
                class: "nested-field-wrapper",
                data: {
                  table_name: association,
                  model_name: association.to_s.classify,
                  controller: "cm-nested-forms",
                  'cm-nested-forms-wrapper-class-value': wrapper_class,
                  'cm-nested-forms-animate-value': animate,
                  'cm-nested-forms-association-value': association,
                  'cm-nested-forms-insertion-node-value': ".insert-cm-nested-position-#{uniq_no}",
                  'cm-nested-forms-insertion-method-value': "append",
                  'default-view': nested_table_field.respond_to?(:default_view_type) ? nested_table_field.default_view_type : 'table'
                } do
      output = case nested_table_field.display_type
                when :table_with_grid
                  render_table_with_grid_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
                when :table
                  render_table_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
                else
                  render_card_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
                end

      output.html_safe
    end
  end

  private

  def render_table_with_grid_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    render partial: '/cm_admin/main/nested_table_with_grid_view',
           locals: {
             form: form,
             association: association,
             nested_table_field: nested_table_field,
             table_name: table_name,
             uniq_no: uniq_no,
             reflection: reflection,
             show_existing: show_existing
           }
  end

  def render_table_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    render partial: '/cm_admin/main/nested_table_view',
           locals: {
             form: form,
             association: association,
             nested_table_field: nested_table_field,
             table_name: table_name,
             uniq_no: uniq_no,
             reflection: reflection,
             show_existing: show_existing
           }
  end

  def render_card_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    render partial: '/cm_admin/main/nested_card_view',
           locals: {
             form: form,
             association: association,
             nested_table_field: nested_table_field,
             table_name: table_name,
             uniq_no: uniq_no,
             reflection: reflection,
             show_existing: show_existing
           }
  end

  def render_nested_fields(form_builder, association, nested_table_field, table_name, view_type)
    render partial: '/cm_admin/main/nested_form_fields',
           locals: {
             f: form_builder,
             assoc_name: association,
             nested_table_field: nested_table_field,
             table_name: table_name,
             view_type: view_type
           }
  end

  def nested_form_remove_link(form_builder, _text = "", options = {})
    output = form_builder.hidden_field(:_destroy,
                                       value: "0",
                                       class: "destroy-field",
                                       data: { nested_destroy_field: true })

    button_class = options[:button_class] || "btn-ghost"
    icon_class = options[:class] || "fa-regular fa-trash-can"

    output + content_tag(:button,
                         type: "button",
                         class: button_class,
                         data: { action: "click->cm-nested-forms#remove" }) do
               content_tag(:i, nil, class: icon_class)
             end
  end

  def nested_form_clone_link(options = {})
    content_tag(:i, nil,
                class: options[:class] || "fa-solid fa-copy btn-ghost",
                data: {
                  section: 'clone-row-item',
                  display_type: options[:display_type] || 'table',
                  table_name: options[:table_name],
                  action: "click->cm-nested-forms#clone"
                })
  end

  def nested_form_positionable_drag_handle(_options = {})
    content_tag(:i, nil,
                class: 'fa-solid fa-grip-dots-vertical btn-ghost cursor-grab')
  end
end

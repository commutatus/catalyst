module NestedFormHelper
  def nested_fields_for(form, association, nested_table_field, options = {})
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
      output = ""

      output += case nested_table_field.display_type
                when :table_with_grid
                  render_table_with_grid_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
                when :table
                  render_table_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
                else
                  render_card_view(form, association, nested_table_field, table_name, reflection, show_existing)
                end

      output.html_safe
    end
  end

  private

  def render_table_with_grid_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    output = ""
    output += content_tag(:div, class: "toggle-btns-section") do
      content_tag(:div, class: "btn-group toggle-btn-group", role: "group", 'aria-label': "Nested Form Toggle") do
        buttons = ""
        if nested_table_field.default_view_type == :table
          buttons += content_tag(:a, nil, class: "btn btn-ghost active", data: { view: "table", action: "click->cm-nested-forms#toggleView" }) do
            content_tag(:i, nil, class: "fa-regular fa-table")
          end
          buttons += content_tag(:a, nil, class: "btn btn-ghost", data: { view: "grid", action: "click->cm-nested-forms#toggleView" }) do
            content_tag(:i, nil, class: "fa-regular fa-grid")
          end
        else
          buttons += content_tag(:a, nil, class: "btn btn-ghost active", data: { view: "grid", action: "click->cm-nested-forms#toggleView" }) do
            content_tag(:i, nil, class: "fa-regular fa-grid")
          end
          buttons += content_tag(:a, nil, class: "btn btn-ghost", data: { view: "table", action: "click->cm-nested-forms#toggleView" }) do
            content_tag(:i, nil, class: "fa-regular fa-table")
          end
        end
        buttons.html_safe
      end
    end

    output += content_tag(:div, class: "nested-form-table-wrapper") do
      content_tag(:table, class: "nested-form-table") do
        content_tag(:thead) do
          content_tag(:tr) do
            columns = ""
            colspan_count = 1
            colspan_count += 1 if nested_table_field.is_positionable.call(form.object)
            colspan_count += 1 if nested_table_field.is_deletable.call(form.object)
            colspan_count += 1 if nested_table_field.is_clonable.call(form.object)

            nested_table_field.fields.each_with_index do |field, index|
              if index.zero?
                columns += content_tag(:th,
                                       nested_table_field.label.to_s.presence || field.label.to_s.presence || field.field_name.to_s.titleize,
                                       data: { field_type: field.input_type, action_title_pad: colspan_count },
                                       colspan: colspan_count,
                                       **field.header_html_attrs)
              else
                columns += content_tag(:th,
                                       I18n.t(field.label.to_s, default: field.label.to_s),
                                       data: { field_type: field.input_type },
                                       **field.header_html_attrs)
              end
            end
            columns.html_safe
          end
        end
        content_tag(:tbody,
                    class: "grid-template-column-#{nested_table_field.grid_column_count} insert-cm-nested-position-#{uniq_no}",
                    data: { section: 'nested-form-body' }) do
          if show_existing
            nested_objects = form.object.send(table_name)
            nested_objects.map do |nested_object|
              next unless nested_object.persisted?

              form.fields_for table_name, nested_object, child_index: nested_object.id do |record|
                render_nested_fields(record, association, nested_table_field, table_name, :table_with_grid)
              end
            end.compact.join.html_safe
          else
            ""
          end
        end
      end
    end

    if form.object._reflections.with_indifferent_access[association.to_s]&.macro == :has_many && nested_table_field.is_creatable.call(form.object)
      output += content_tag(:div, class: "nested-table-footer") do
        button_tag(nested_table_field.submit_text,
                   type: "button",
                   class: "btn btn-primary",
                   data: { action: "click->cm-nested-forms#add" })
      end
    end

    output += content_tag(:template, data: { 'cm-nested-forms-target': "template" }) do
      form.fields_for table_name, (reflection&.klass || association.to_s.classify.constantize).new, child_index: "NEW_RECORD" do |record|
        render_nested_fields(record, association, nested_table_field, table_name, :table_with_grid)
      end
    end

    output += content_tag(:div, "", data: { 'cm-nested-forms-target': "container" })
    output.html_safe
  end

  def render_table_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    output = content_tag(:div, class: "nested-form-table-wrapper") do
      content_tag(:table, class: "nested-form-table") do
        thead_content = content_tag(:thead) do
          content_tag(:tr) do
            columns = ""
            colspan_count = 0
            colspan_count += 1 if nested_table_field.is_positionable.call(form.object)
            colspan_count += 1 if nested_table_field.is_deletable.call(form.object)
            colspan_count += 1 if nested_table_field.is_clonable.call(form.object)

            columns += content_tag(:th, "", data: { action_title_pad: colspan_count }, colspan: colspan_count) if colspan_count.positive?
            columns += content_tag(:th, "Sl No.", data: { behaviour: "action-icons" }) if nested_table_field.show_serial_numbers.call(form.object)

            nested_table_field.fields.each_with_index do |field, index|
              is_required = nested_field_presence_validated?(association, field)
              header_label = if index.zero?
                               nested_table_field.label.to_s.presence || field.label.to_s.presence || field.field_name.to_s.titleize
                             else
                               I18n.t(field.label.presence, default: field.label.to_s)
                             end

              columns += content_tag(:th) do
                content = content_tag(:span, header_label, class: ("required-label" if is_required))
                if index.zero?
                  colspan_attr = colspan_count.positive? ? { colspan: colspan_count } : {}
                  content_tag(:span, content, data: { field_type: field.input_type, action_title_pad: colspan_count }, **field.header_html_attrs,
                                              **colspan_attr)
                else
                  content_tag(:span, content, data: { field_type: field.input_type }, **field.header_html_attrs)
                end
              end
            end
            columns.html_safe
          end
        end

        tbody_content = content_tag(:tbody,
                    class: "insert-cm-nested-position-#{uniq_no}",
                    data: { section: 'nested-form-body' }) do
          if show_existing
            nested_objects = form.object.send(table_name)
            nested_objects.map do |nested_object|
              next unless nested_object.persisted?

              form.fields_for table_name, nested_object, child_index: nested_object.id do |record|
                render_nested_fields(record, association, nested_table_field, table_name, :table)
              end
            end.compact.join.html_safe
          else
            ""
          end
        end
        
        (thead_content + tbody_content).html_safe
      end
    end
    if form.object._reflections.with_indifferent_access[association.to_s]&.macro == :has_many && nested_table_field.is_creatable.call(form.object)
      output += content_tag(:div, class: "nested-table-footer") do
        button_tag(nested_table_field.submit_text,
                   type: "button",
                   class: "btn btn-primary",
                   data: { action: "click->cm-nested-forms#add" })
      end
    end

    output += content_tag(:template, data: { 'cm-nested-forms-target': "template" }) do
      form.fields_for table_name, (reflection&.klass || association.to_s.classify.constantize).new, child_index: "NEW_RECORD" do |record|
        render_nested_fields(record, association, nested_table_field, table_name, :table)
      end
    end

    output += content_tag(:div, "", data: { 'cm-nested-forms-target': "container" })
    output.html_safe
  end

  def render_card_view(form, association, nested_table_field, table_name, reflection, show_existing)
    output = content_tag(:div, class: "nested-form", data: { section: 'nested-form-body' }) do
      if show_existing
        nested_objects = form.object.send(table_name)
        nested_objects.map do |nested_object|
          next unless nested_object.persisted?

          form.fields_for table_name, nested_object, child_index: nested_object.id do |record|
            render_nested_fields(record, association, nested_table_field, table_name, :card)
          end
        end.compact.join.html_safe
      else
        ""
      end
    end

    if form.object._reflections.with_indifferent_access[association.to_s]&.macro == :has_many
      output += content_tag(:div, class: "links mt-3") do
        button_tag(nested_table_field.submit_text,
                   type: "button",
                   class: "d-inline-block btn btn-primary mt-2",
                   data: { action: "click->cm-nested-forms#add" })
      end
    end

    output += content_tag(:template, data: { 'cm-nested-forms-target': "template" }) do
      form.fields_for table_name, (reflection&.klass || association.to_s.classify.constantize).new, child_index: "NEW_RECORD" do |record|
        render_nested_fields(record, association, nested_table_field, table_name, :card)
      end
    end

    output += content_tag(:div, "", data: { 'cm-nested-forms-target': "container" })
    output.html_safe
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

  def cm_stimulus_remove_link(form_builder, _text = "", options = {})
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

  def cm_stimulus_clone_link(options = {})
    content_tag(:i, nil,
                class: options[:class] || "fa-solid fa-copy btn-ghost",
                data: {
                  section: 'clone-row-item',
                  display_type: options[:display_type] || 'table',
                  table_name: options[:table_name],
                  action: "click->cm-nested-forms#clone"
                })
  end

  def cm_stimulus_drag_handle(_options = {})
    content_tag(:i, nil,
                class: 'fa-solid fa-grip-dots-vertical btn-ghost cursor-grab',
                data: { behaviour: 'action-icons' })
  end
end

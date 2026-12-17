module NestedFormHelper
  def nested_fields_for(form:, association:, nested_table_field:, options: {})
    reflection = form.object._reflections.with_indifferent_access[association]
    table_name = reflection&.name || association
    wrapper_class = options[:wrapper_class] || "nested-fields"
    animate = options[:animate].nil? || options[:animate]
    uniq_no = options[:uniq_no] || Random.rand(10_000)
    show_existing = options[:show_existing].nil? || options[:show_existing]

    wrapper_options = merge_wrapper_options(
      {class: "nested-field-wrapper",
       data: {table_name: association, model_name: association.to_s.classify, controller: "ct-nested-forms",
              "ct-nested-forms-wrapper-class-value": wrapper_class, "ct-nested-forms-animate-value": animate,
              "ct-nested-forms-association-value": association, "ct-nested-forms-insertion-method-value": "append",
              "ct-nested-forms-insertion-node-value": ".insert-ct-nested-position-#{uniq_no}",
              "default-view": nested_table_field.respond_to?(:default_view_type) ? nested_table_field.default_view_type : "table",
              ct_id: nested_table_field.field_name, toggle_ct_class: "nested-field-wrapper"}},
      nested_table_field.html_attrs
    )
    content_tag :div, **wrapper_options do
      output = case nested_table_field.display_type
      when :table_with_grid then render_table_with_grid_view(form, association, nested_table_field, table_name, uniq_no, reflection,
        show_existing)
      when :table then render_table_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
      else render_card_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
      end
      output.html_safe
    end
  end

  NESTED_FORM_ROW_ACTIONS = {position: :is_positionable, delete: :is_deletable, clone: :is_clonable}.freeze

  # The header and tbody shared by the nested form table and its grid variant;
  # the rows (nested_form_row) are passed as the block.
  def nested_form_table(form:, association:, nested_table_field:, uniq_no:, reflection:, layout: :table)
    fields = nested_table_field.fields
    table_layout = layout == :table
    columns = nested_form_table_columns(form, association, nested_table_field, reflection)
    action_count = columns[:actions].size
    # The first column's body cells (nested_form_fields) read this attribute back from the field.
    (fields.first.header_html_attrs ||= {})["data-action-title-pad"] = action_count if table_layout && fields.any?

    Catalyst::UI::NestedFormTable::Component.new(
      fields:, layout:, title: nested_table_field.label,
      action_columns: action_count,
      serial_numbers: columns[:serial_numbers],
      required: table_layout ? fields.select { |field| nested_field_presence_validated?(association, field) }.map(&:field_name) : [],
      drawer_urls: table_layout ? nested_form_drawer_urls(form, fields, reflection) : {},
      grid_active: nested_table_field.default_view_type == :grid,
      grid_columns: nested_table_field.grid_column_count,
      body_class: "insert-cm-nested-position-#{uniq_no}"
    )
  end

  # One row of a nested form table; the field cells are passed as the block. It
  # renders the action and serial cells the table's header has, so call it after
  # nested_form_table. Rendered on its own, it falls back to what the row allows.
  def nested_form_row(form, nested_table_field, table_name, layout: :table)
    allowed = nested_form_row_actions(nested_table_field, form.object)
    columns = (@nested_form_table_columns || {})[nested_table_field] ||
      {actions: allowed, serial_numbers: nested_table_field.show_serial_numbers.call(form.object)}

    Catalyst::UI::NestedFormTable::Row::Component.new(
      form:, table_name:, allowed:,
      action_columns: NESTED_FORM_ROW_ACTIONS.keys & (columns[:actions] | allowed),
      serial_numbers: layout == :table && columns[:serial_numbers]
    )
  end

  private

  # The action and serial columns of a nested form table. The DSL lambdas can
  # answer differently for the parent, each nested record and a new row, so a
  # column exists when any of them asks for it; the header and every row then
  # render the same cells.
  def nested_form_table_columns(form, association, nested_table_field, reflection)
    table_name = reflection&.name || association
    blank_record = (reflection&.klass || association.to_s.classify.constantize).new
    objects = [form.object, *Array.wrap(form.object.public_send(table_name)), blank_record]

    (@nested_form_table_columns ||= {})[nested_table_field] = {
      actions: objects.flat_map { |object| nested_form_row_actions(nested_table_field, object) }.uniq,
      serial_numbers: objects.any? { |object| nested_table_field.show_serial_numbers.call(object) }
    }
  end

  def nested_form_row_actions(nested_table_field, object)
    NESTED_FORM_ROW_ACTIONS.select { |_action, check| nested_table_field.public_send(check).call(object) }.keys
  end

  def nested_form_drawer_urls(form, fields, reflection)
    fields.select { |field| field.can_create_new_entity.present? }.to_h do |field|
      model_name = find_model_name(form, field, reflection&.klass&.new)
      [field.field_name, build_drawer_fetch_url(form, field, model_name)]
    end
  end

  def render_table_with_grid_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    render partial: "/catalyst/main/nested_table_with_grid_view",
      locals: {form:, association:, nested_table_field:, table_name:, uniq_no:, reflection:, show_existing:}
  end

  def render_table_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    render partial: "/catalyst/main/nested_table_view",
      locals: {form:, association:, nested_table_field:, table_name:, uniq_no:, reflection:, show_existing:}
  end

  def render_card_view(form, association, nested_table_field, table_name, uniq_no, reflection, show_existing)
    render partial: "/catalyst/main/nested_card_view",
      locals: {form:, association:, nested_table_field:, table_name:, uniq_no:, reflection:, show_existing:}
  end

  def render_nested_fields(form_builder, association, nested_table_field, table_name, view_type)
    render partial: "/catalyst/main/nested_form_fields",
      locals: {f: form_builder, assoc_name: association, nested_table_field:, table_name:, view_type:}
  end

  public

  # Row controls, public because NestedFormTable::Row renders them through `helpers`.
  def nested_form_remove_link(form_builder, _text = "", options = {})
    output = form_builder.hidden_field(:_destroy,
      value: "0",
      class: "destroy-field",
      data: {nested_destroy_field: true})

    button_class = options[:button_class] || "btn-ghost"
    icon_class = options[:class] || "fa-regular fa-trash-can"

    output + content_tag(:button,
      type: "button",
      class: button_class,
      data: {action: "click->ct-nested-forms#remove"}) do
               content_tag(:i, nil, class: icon_class)
             end
  end

  def nested_form_clone_link(options = {})
    content_tag(:i, nil,
      class: options[:class] || "fa-solid fa-copy btn-ghost",
      data: {
        section: "clone-row-item",
        display_type: options[:display_type] || "table",
        table_name: options[:table_name],
        action: "click->ct-nested-forms#clone"
      })
  end

  def nested_form_positionable_drag_handle(_options = {})
    content_tag(:i, nil,
      class: "fa-solid fa-grip-dots-vertical btn-ghost cursor-grab")
  end
end

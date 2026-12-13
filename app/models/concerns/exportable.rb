# frozen_string_literal: true

module Exportable
  extend ActiveSupport::Concern
  include ActionView::Helpers::DateHelper
  include ActionView::Helpers::SanitizeHelper
  include Catalyst::ViewHelpers

  def attach_export_file
    file_path = generate_excel
    return unless file_path

    filename = file_path.split("/").last
    export_file.attach(io: File.open(file_path), filename:)
  rescue => e
    mark_failed(e.message)
    raise e
  ensure
    File.delete(file_path) if file_path && File.exist?(file_path)
  end

  def generate_excel
    params = self.params.with_indifferent_access
    model = Catalyst::Model.find_by(name: params[:class_name])
    raise ArgumentError, "#{params[:class_name].inspect} is not a Catalyst model" unless model

    klass = model.ar_model
    action_name = params[:action_name] || "index"
    current_action = Catalyst::Models::Action.find_by(model, name: action_name)

    records = fetch_export_records(klass, params, model, action_name, current_action)
    records = apply_calendar_day_restriction(records, params, current_action)
    if params[:selected_ids].present?
      ids = params[:selected_ids].split(",").map(&:strip).reject(&:blank?)
      records = if records.respond_to?(:where)
        records.where(id: ids)
      else
        records.select { |r| ids.include?(r.id.to_s) }
      end
    end

    filter_params = Catalyst::Utils.decode_filter_params(params[:filters]) || {}
    filter_params = filter_params.slice("search", "advanced") if filter_params["advanced"].present?
    filtered_data = if params[:table_source_method].present?
      records
    else
      filter_definitions = export_filter_definitions(params, current_action)
      Catalyst::Models::Filter.filtered_data(filter_params, records, filter_definitions)
    end
    sort_params = params[:sort].to_h
    if sort_params.present? && filtered_data.respond_to?(:order) && !filtered_data.is_a?(Array)
      sort_model = Catalyst::Model.find_by(name: params[:associated_class_name]) || model
      filtered_data = Catalyst::Models::Sort.apply_sorts(ct_model: sort_model, records: filtered_data, sort_params:)
    end
    selected_columns = get_selected_columns(class_name: params[:class_name], action_name: params[:action_name],
      columns: params[:columns], table_source_method: params[:table_source_method],
      current_action:)
    file_path = "#{Rails.root}/tmp/#{model.constant_name}_data_#{DateTime.now.strftime("%Y-%m-%d_%H-%M-%S")}.xlsx"
    file_path if create_workbook(model, filtered_data, file_path, selected_columns, action_name)
  end

  def get_selected_columns(class_name:, action_name:, columns:, table_source_method:, current_action: nil)
    available_columns = Catalyst::Model.find_by(name: class_name)&.available_fields&.dig(action_name.to_sym)

    available_columns = available_columns_for_table(available_columns, table_source_method) if table_source_method.present?

    ar_model = Catalyst::Model.find_by(name: class_name).ar_model

    url_column = Catalyst::Models::Column.new(:_record_url, header: "URL", exportable: true, field_type: :string) if columns&.include?("_record_url")

    selected = available_columns.filter do |col|
      columns.include?(col.field_name.to_s) && !%w[id formatted_id].include?(col.field_name.to_s) && col.exportable
    end

    if current_action&.action_type == :dashboard
      export_columns = Array(selected)
    else
      id_columns = build_id_columns(ar_model, columns, available_columns)
      export_columns = id_columns + Array(selected)
      export_columns.unshift(url_column) if url_column.present?
    end
    export_columns
  end

  def exportable_columns(klass, action_name: :index)
    klass.available_fields[action_name].select(&:exportable)
  end

  class_methods do
    def email_html_body(model, expires_at)
      <<~HTML
        <p style="color: #333333; font-weight: 700; font-size: 16px; line-height: 36px; margin: 0; margin-bottom: 16px;">
          #{model} Export is ready
        </p>
        <div style="margin-bottom: 40px;">
          <p>
            The download link will expire at <strong>#{expires_at.strftime("%H:%M:%S")} UTC</strong> on <strong>#{expires_at.strftime("%B %d, %Y")}.</strong>
          </p>
          <p>Make sure to save the file before the link expires.</p>
        </div>
      HTML
    end
  end

  private

  def find_table_widget(available_columns, table_source_method)
    available_columns.flat_map do |col|
      next unless col.is_a?(Catalyst::Models::Row)

      col.sections.flat_map do |section|
        section.widgets.select do |widget|
          widget.is_a?(Catalyst::Models::Table) && widget.source_method.to_s == table_source_method.to_s
        end
      end
    end.first
  end

  def available_columns_for_table(available_columns, table_source_method)
    target_table = find_table_widget(available_columns, table_source_method)
    return [] unless target_table

    target_table.columns
  end

  def build_id_columns(ar_model, columns, available_columns)
    return [] if columns.blank?

    has_formatted_id = ar_model.column_names.include?("formatted_id")
    result = []

    formatted_id_column = available_columns.find { |col| col.field_name == :formatted_id }
    id_column = available_columns.find { |col| col.field_name == :id }
    if has_formatted_id
      if columns.include?("id")
        result << Catalyst::Models::Column.new(:id, header: id_column&.header || "System ID", exportable: true,
          field_type: :integer)
      end
      if columns.include?("formatted_id")
        result << Catalyst::Models::Column.new(:formatted_id, header: formatted_id_column&.header || "ID", exportable: true,
          field_type: :string)
      end
    elsif columns.include?("id")
      result << Catalyst::Models::Column.new(:id, header: id_column&.header || "System ID", exportable: true,
        field_type: export_id_field_type(id_column),
        export_method: id_column&.export_method)
    end

    result
  end

  def export_id_field_type(id_column)
    field_type = id_column&.field_type
    return :integer if field_type.nil? || field_type.to_s == "association"

    field_type
  end

  def fetch_export_records(klass, params, model, action_name, current_action)
    if params[:table_source_method].present?
      policy_scoped = Catalyst::Authorization.policy_scope(params[:class_name], :index, klass)
      filter_params = Catalyst::Utils.decode_filter_params(params[:filters]) || {}
      scoped_filters = scope_filters_to_dashboard(filter_params, current_action)
      klass.public_send(export_table_source_method(model, action_name, params[:table_source_method]), policy_scoped, scoped_filters)
    elsif params[:associated_class_name].present? && params[:parent_id].present?
      fetch_child_records(klass, params, model, action_name)
    else
      Catalyst::Authorization.policy_scope(params[:class_name], :index, klass)
    end
  end

  # The export request names these methods; only ones the model's DSL declares may be called.
  def export_table_source_method(model, action_name, table_source_method)
    widget = find_table_widget(Array(model.available_fields&.dig(action_name.to_sym)), table_source_method)
    raise ArgumentError, "#{table_source_method.inspect} is not a table on #{model.name}##{action_name}" unless widget

    widget.source_method
  end

  def export_child_association(model, child_records)
    association = model.available_actions.filter_map(&:child_records).map(&:to_s).find { |name| name == child_records.to_s }
    raise ArgumentError, "#{child_records.inspect} is not a tab association on #{model.name}" unless association

    association
  end

  def apply_calendar_day_restriction(records, params, current_action)
    return records unless params[:calendar_day].present? && current_action&.calendar?
    return records unless records.respond_to?(:where)

    day = Catalyst::Models::CalendarMonth.day(params[:calendar_day])
    return records unless day

    calendar = current_action.calendar_attr
    end_field = calendar[:end_field] || calendar[:date_field]
    records.where(calendar[:date_field] => ..day.end_of_day)
      .where(end_field => day.beginning_of_day..)
  end

  def fetch_child_records(klass, params, model, action_name)
    parent_scoped = Catalyst::Authorization.policy_scope(model.name, :show, klass)
    parent_record = Catalyst::Authorization.find_record(parent_scoped, params[:parent_id])
    child_records = parent_record.public_send(export_child_association(model, params[:child_records]))
    Catalyst::Authorization.policy_scope(model.name, action_name, child_records)
  end

  def export_filter_definitions(params, current_action)
    associated_model = if params[:associated_class_name].present?
      Catalyst::Model.find_by(name: params[:associated_class_name])
    end
    associated_index_action = if associated_model
      Catalyst::Models::Action.find_by(associated_model, name: "index")
    end

    return associated_index_action.filters if associated_index_action&.filters.present?
    return current_action.filters if current_action&.filters.present?

    associated_index_action&.filters || current_action&.filters || []
  end

  def format_record(record, columns, model)
    columns.each_with_object({}) do |column, hash|
      hash[column.field_name] = if column.field_name.to_s == "_record_url"
        generate_record_url(record, model)
      else
        safe_export_value(record, column)
      end
    end
  end

  def safe_export_value(record, column)
    value = if record.respond_to?(column.export_method)
      record.send(column.export_method)
    else
      record.send(column.field_name)
    end
    format_value(value:, column:, record:)
  rescue => e
    Catalyst.report_error(e, model: record.class.name, field: column.field_name, record_id: record.try(:id))
    self.processing_errors = Array(processing_errors) + [{model: record.class.name, field: column.field_name,
                                                          record_id: record.try(:id), error: e.message}]
    "ERR: Contact Support"
  end

  def format_value(value: nil, column: nil, record: nil)
    field_type = column.field_type
    case field_type
    when :enum
      value.to_s.titleize
    when :date
      value.respond_to?(:strftime) ? value.strftime(column&.format || "%Y-%m-%d") : value.to_s
    when :datetime
      return value.to_s unless value.respond_to?(:strftime)

      format_export_datetime(value, column, record)
    when :rich_text
      rich_text_to_axlsx(value.to_s)
    else
      value.to_s
    end
  end

  def format_export_datetime(value, column, record)
    timezone = resolve_field_attribute(record, column, :timezone) if column&.timezone.present?
    format = column&.format || "%b %-d, %Y, %-l:%M %p"

    if timezone.present?
      value.in_time_zone(timezone).strftime(format)
    else
      value.strftime(format)
    end
  end

  def rich_text_to_axlsx(html)
    return "" if html.blank?

    segments = html_to_segments(Nokogiri::HTML.fragment(html))
    return "" if segments.empty?

    rt = Axlsx::RichText.new
    segments.each do |seg|
      opts = {}
      opts[:b] = true if seg[:b]
      opts[:i] = true if seg[:i]
      rt.add_run(seg[:text], opts)
    end
    rt
  end

  def html_to_segments(node, bold: false, italic: false)
    node.children.flat_map { |child| node_segment(child, bold:, italic:) }
  end

  def node_segment(node, bold: false, italic: false)
    if node.text?
      seg = {text: node.text}
      seg[:b] = true if bold
      seg[:i] = true if italic
      return [seg]
    end

    case node.name
    when "strong", "b"
      html_to_segments(node, bold: true, italic:)
    when "em", "i"
      html_to_segments(node, bold:, italic: true)
    when "br"
      [{text: "\n"}]
    when "p", "div", "blockquote", "h1", "h2", "h3", "h4", "h5", "h6"
      inner_bold = bold || node.name.start_with?("h")
      segs = html_to_segments(node, bold: inner_bold, italic:)
      segs.empty? ? [] : segs + [{text: "\n"}]
    when "ul"
      node.css("li").flat_map do |li|
        segs = html_to_segments(li, bold:, italic:)
        segs.empty? ? [] : [{text: "\u2022 "}] + segs + [{text: "\n"}]
      end
    when "ol"
      node.css("li").each.with_index(1).flat_map do |li, idx|
        segs = html_to_segments(li, bold:, italic:)
        segs.empty? ? [] : [{text: "#{idx}. "}] + segs + [{text: "\n"}]
      end
    when "a"
      href = node.attr("href").to_s.strip
      text = node.text.strip
      display = (href.present? && href != text) ? "#{text} (#{href})" : text
      display.present? ? [{text: display}] : []
    when "action-text-attachment"
      text = render_attachment_node(node)
      text.present? ? [{text:}] : []
    else
      html_to_segments(node, bold:, italic:)
    end
  end

  def render_attachment_node(node)
    content_type = node.attr("content-type").to_s
    if content_type == "application/vnd.actiontext.mention"
      render_mention_attachment(node)
    else
      render_file_attachment(node)
    end
  end

  def render_mention_attachment(node)
    sgid = node.attr("sgid")
    return "" if sgid.blank?

    record = ActionText::Attachable.from_attachable_sgid(sgid)
    name = if record.respond_to?(:ct_display_name)
      record.ct_display_name
    elsif record.respond_to?(:full_name)
      record.full_name
    elsif record.respond_to?(:name)
      record.name
    else
      record.to_s
    end
    "@#{name}"
  rescue
    node.attr("caption").presence || ""
  end

  def render_file_attachment(node)
    filename = node.attr("filename").presence
    url = node.attr("url").presence
    return filename || url || "[Attachment]" unless filename && url

    "#{filename} (#{url})"
  end

  def generate_record_url(record, model)
    be_url = Rails.application.credentials[:be_url]
    return nil unless be_url.present?

    record_id = record_identifier(record)
    record_model = Catalyst::Model.find_by(name: record.class.name) || model
    path = Catalyst::RouteHelper.ct_path(:show, record_model, record_id)
    "#{be_url}#{path}"
  rescue
    nil
  end

  def record_identifier(record)
    if record.respond_to?(:formatted_id) && record.formatted_id.present?
      record.formatted_id
    else
      record.to_param
    end
  end

  def create_workbook(ct_model, records, file_path, selected_columns, action_name = "index")
    columns = if selected_columns.present?
      selected_columns.compact
    else
      exportable_columns(ct_model, action_name: action_name.to_sym)
    end
    return if columns.empty?

    url_column_index = columns.index { |col| col.field_name.to_s == "_record_url" }
    include_keys = include_keys_for_columns(columns)

    package = Axlsx::Package.new
    workbook = package.workbook
    sheet = add_export_worksheet(workbook, columns)

    stream_records(records, include_keys) do |record|
      row_hash = format_record(record, columns, ct_model)
      flat = Catalyst::Utils.flatten_hash(row_hash)
      row_data = columns.map { |col| flat[col.field_name.to_s] }
      sheet.add_row(row_data)

      if url_column_index && row_data[url_column_index].present?
        cell = sheet.rows.last.cells[url_column_index]
        sheet.add_hyperlink(location: row_data[url_column_index], ref: cell)
      end

      sheet = add_export_worksheet(workbook, columns) if sheet.rows.count >= MAX_ROWS_PER_SHEET
    end

    package.serialize(file_path)
    file_path
  end

  MAX_ROWS_PER_SHEET = 1_048_576

  def stream_records(records, include_keys, &)
    base = if records.respond_to?(:includes) && !records.is_a?(Array)
      records.includes(include_keys)
    else
      records
    end

    if base.respond_to?(:find_each) && !base.is_a?(Array) && !custom_order?(base)
      base.find_each(batch_size: 1000, &)
    else
      base.each(&)
    end
  end

  def custom_order?(relation)
    relation.respond_to?(:order_values) && relation.order_values.present?
  end

  def include_keys_for_columns(columns)
    column_names = columns.map(&:field_name).map(&:to_s)
    deserialized = Catalyst::Utils.deserialize_csv_columns(column_names, :as_json_params)
    deserialized[:include].keys
  end

  def add_export_worksheet(workbook, columns)
    sheet = workbook.add_worksheet
    sheet.add_row(columns.map(&:header), b: true)
    sheet.column_widths(*[22] * columns.size)
    sheet
  end
end

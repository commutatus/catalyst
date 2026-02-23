# frozen_string_literal: true

module Exportable
  extend ActiveSupport::Concern
  include ActionView::Helpers::DateHelper
  include ActionView::Helpers::SanitizeHelper
  include CmAdmin::ViewHelpers

  CustomField = Struct.new(:field_name, :field_type, :export_method)
  WorkbookColumn = Struct.new(:field_name, :header)

  def attach_export_file
    file_path = generate_excel
    filename = file_path&.split('/')&.last
    export_file.attach(io: File.open(file_path), filename:)
  rescue StandardError => e
    mark_failed(e.message)
    raise e
  end

  def generate_excel
    params = self.params.with_indifferent_access
    klass = params[:class_name].constantize
    model = CmAdmin::Model.find_by(name: params[:class_name])
    action_name = params[:action_name] || 'index'
    current_action = CmAdmin::Models::Action.find_by(model, name: action_name)

    records = fetch_export_records(klass, params, model, action_name, current_action)
    records = records.includes(current_action.eager_load_associations) if should_eager_load?(records, current_action)

    filter_params = JSON.parse(params[:filters] || '{}')
    filtered_data = if params[:table_source_method].present?
                      records
                    else
                      CmAdmin::Models::Filter.filtered_data(filter_params, records,
                                                            current_action.filters)
                    end

    custom_columns = params[:custom_columns].present? ? JSON.parse(params[:custom_columns]) : nil
    formatted_data = format_records(filtered_data, model, params[:columns] || [], action_name: action_name, custom_columns: custom_columns)

    file_path = "#{Rails.root}/tmp/#{model.name}_data_#{DateTime.now.strftime('%Y-%m-%d_%H-%M-%S')}.xlsx"
    create_workbook(model, formatted_data, file_path, custom_columns: custom_columns)
    file_path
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
            The download link will expire at <strong>#{expires_at.strftime('%H:%M:%S')} UTC</strong> on <strong>#{expires_at.strftime('%B %d, %Y')}.</strong>
          </p>
          <p>Make sure to save the file before the link expires.</p>
        </div>
      HTML
    end
  end

  private

  def find_dashboard_tables(current_action)
    return [] unless current_action.respond_to?(:available_fields)

    # Look through available_fields for the action to find tables
    available_fields = current_action.available_fields[current_action.name.to_sym] || []

    # Find all table objects in the available fields
    tables = available_fields.select { |field| field.is_a?(CmAdmin::Models::Table) }

    # If no tables found in available_fields, try to find them in the action's structure
    tables = extract_tables_from_action_structure(current_action) if tables.blank?

    # Return columns from all tables found (for now, we'll use the first one)
    tables.present? ? tables.first.columns : []
  end

  def extract_tables_from_action_structure(action)
    tables = []

    # Try to access tables through the action's internal structure
    # This might need adjustment based on how cm_admin stores dashboard tables
    if action.respond_to?(:rows)
      action.rows.each do |row|
        next unless row.respond_to?(:sections)

        row.sections.each do |section|
          tables.concat(section.tables) if section.respond_to?(:tables)
        end
      end
    end

    # Also try to access tables directly from the action if they're stored there
    tables.concat(action.tables) if action.respond_to?(:tables)

    tables
  end

  def should_eager_load?(records, current_action)
    records.respond_to?(:includes) && !records.is_a?(Array) && current_action.eager_load_associations.present?
  end

  def fetch_export_records(klass, params, model, action_name, current_action)
    if params[:table_source_method].present?
      policy_scoped = "CmAdmin::#{params[:class_name]}PolicyIndexScope".constantize.new(Current.user, klass).resolve
      filter_params = JSON.parse(params[:filters] || '{}')
      scoped_filters = scope_filters_to_dashboard(filter_params, current_action)
      klass.send(params[:table_source_method], policy_scoped, scoped_filters)
    elsif params[:associated_class_name].present? && params[:parent_id].present?
      fetch_child_records(klass, params, model, action_name)
    else
      "CmAdmin::#{params[:class_name]}PolicyIndexScope".constantize.new(Current.user, klass).resolve
    end
  end

  def fetch_child_records(klass, params, model, action_name)
    parent_scoped = "CmAdmin::#{model.name}PolicyShowScope".constantize.new(Current.user, klass).resolve
    parent_record = parent_scoped.respond_to?(:friendly) ? parent_scoped.friendly.find(params[:parent_id]) : parent_scoped.find(params[:parent_id])
    child_records = parent_record.send(params[:child_records])
    "CmAdmin::#{model.name}Policy#{action_name.classify}Scope".constantize.new(Current.user, child_records).resolve
  end

  def scope_filters_to_dashboard(all_filters, current_action)
    return {} if all_filters.blank? || current_action.nil?
    return {} if current_action.filters.blank?

    valid_columns = current_action.filters.map(&:db_column_name).compact.map(&:to_s)
    scoped = {}
    %i[multi_select single_select date range].each do |type|
      next unless all_filters[type].present?

      filtered = all_filters[type].select { |key, _| valid_columns.include?(key.to_s) }
      scoped[type] = filtered if filtered.present?
    end
    scoped[:search] = all_filters[:search] if all_filters[:search].present?
    scoped
  end

  def format_records(records, model, selected_columns, action_name: :index, custom_columns: nil)
    deserialized = CmAdmin::Utils.deserialize_csv_columns(selected_columns, :as_json_params)
    fields = build_fields(model, action_name, custom_columns)
    records_to_process = prepare_records(records, deserialized)
    iterator = records_to_process.respond_to?(:find_each) && !records_to_process.is_a?(Array) ? :find_each : :each

    records_to_process.send(iterator).map do |record|
      build_record_hash(record, selected_columns, fields, model, action_name, custom_columns)
    end
  end

  def build_fields(model, action_name, custom_columns)
    return model.available_fields[action_name.to_sym].select { |f| f.is_a?(CmAdmin::Models::Column) } unless custom_columns.present?

    custom_columns.map do |col|
      next col unless col.is_a?(Hash)

      field_name = (col['field_name'] || col[:field_name])&.to_sym
      field_type = (col['field_type'] || col[:field_type])&.to_sym || :string
      export_method = (col['export_method'] || col[:export_method] || field_name)&.to_sym
      CustomField.new(field_name, field_type, export_method)
    end
  end

  def prepare_records(records, deserialized)
    return records unless records.respond_to?(:includes) && !records.is_a?(Array)

    records.includes(deserialized[:include].keys)
  end

  def build_record_hash(record, selected_columns, fields, model, action_name, custom_columns)
    selected_columns.each_with_object({}) do |col_name, hash|
      column = find_column_for_field(col_name, fields, model, action_name, custom_columns)
      next unless column.present?

      value = extract_value(record, column)
      hash[column.field_name] = format_value(value, column.field_type)
    end
  end

  def find_column_for_field(col_name, fields, model, action_name, custom_columns)
    # Try to find in custom fields first
    return fields.find { |f| f.field_name.to_sym == col_name.to_sym } if custom_columns.present?

    # Fall back to model fields
    model_fields = model.available_fields[action_name.to_sym].select { |f| f.is_a?(CmAdmin::Models::Column) }
    model_fields.find { |f| f.field_name.to_sym == col_name.to_sym }
  end

  def extract_value(record, column)
    return record.send(column.export_method) if record.respond_to?(column.export_method)
    return record.send(column.field_name) if record.respond_to?(column.field_name)

    nil
  end

  def format_value(value, field_type)
    case field_type
    when :enum then value.to_s.titleize
    when :datetime, :date then value.respond_to?(:strftime) ? value.strftime('%Y-%m-%d %H:%M:%S') : value.to_s
    else value.to_s
    end
  end

  def create_workbook(cm_model, records, file_path, custom_columns: nil)
    flattened = records.map { |r| CmAdmin::Utils.flatten_hash(r) }
    return if flattened.empty?

    columns = build_workbook_columns(cm_model, flattened, custom_columns)

    xl = Axlsx::Package.new
    xl.workbook.add_worksheet do |sheet|
      sheet.add_row columns.map(&:header), b: true
      flattened.each { |record| sheet.add_row(columns.map { |col| record[col.field_name.to_s] }) }
      sheet.column_widths(*Array.new(columns.size, 22))
    end
    xl.serialize(file_path)
  end

  def build_workbook_columns(cm_model, flattened, custom_columns)
    return exportable_columns(cm_model).select { |c| flattened.first.keys.include?(c.field_name.to_s) } unless custom_columns.present?

    custom_columns.map do |col|
      next col unless col.is_a?(Hash)

      field_name = (col['field_name'] || col[:field_name])&.to_s
      header = (col['header'] || col[:header]) || field_name.humanize
      WorkbookColumn.new(field_name, header)
    end
  end
end

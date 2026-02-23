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
    if records.respond_to?(:includes) && !records.is_a?(Array) && current_action.eager_load_associations.present?
      records = records.includes(current_action.eager_load_associations)
    end

    filtered_data = params[:table_source_method].present? ? records : apply_filters(records, params, current_action)
    selected_columns = get_selected_columns(params[:class_name], params[:action_name],
                                            params[:columns], params[:table_source_method])
    formatted_data = format_records(filtered_data, model, selected_columns, action_name)
    file_path = "#{Rails.root}/tmp/#{model.name}_data_#{DateTime.now.strftime('%Y-%m-%d_%H-%M-%S')}.xlsx"
    create_workbook(model, formatted_data, file_path, selected_columns)
    file_path
  end

  def get_selected_columns(class_name, action_name, columns, table_source_method)
    available_columns = CmAdmin::Model.find_by(name: class_name)&.available_fields&.dig(action_name.to_sym)
    if table_source_method.present?
      target_table = available_columns.flat_map do |col|
        next unless col.is_a?(CmAdmin::Models::Row)

        col.sections.flat_map do |section|
          section.widgets.select do |widget|
            widget.is_a?(CmAdmin::Models::Table) && widget.source_method.to_s == table_source_method.to_s
          end
        end
      end.first
      table_columns = target_table.columns.index_by { |col| col.field_name.to_s }
      columns.map { |column_name| table_columns[column_name] }.compact
    else
      available_columns&.filter { |col| columns.include?(col.field_name.to_s) }
    end
  end

  def apply_filters(records, params, current_action)
    filters = params[:filters] || '{}'
    filter_params = filters.is_a?(String) ? JSON.parse(filters) : filters
    CmAdmin::Models::Filter.filtered_data(filter_params, records, current_action.filters)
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

  def format_records(records, model, selected_columns, action_name)
    columns = selected_columns.present? ? selected_columns : model.available_fields[action_name.to_sym].select { |f| f.is_a?(CmAdmin::Models::Column) }
    column_names = columns.map(&:field_name).map(&:to_s)

    deserialized = CmAdmin::Utils.deserialize_csv_columns(column_names, :as_json_params)
    records_to_process = records.respond_to?(:includes) && !records.is_a?(Array) ? records.includes(deserialized[:include].keys) : records
    iterator = records_to_process.respond_to?(:find_each) && !records_to_process.is_a?(Array) ? :find_each : :each

    records_to_process.send(iterator).map do |record|
      columns.each_with_object({}) do |column, hash|
        value = if record.respond_to?(column.export_method)
                  record.send(column.export_method)
                else
                  (record.respond_to?(column.field_name) ? record.send(column.field_name) : nil)
                end
        hash[column.field_name] = format_value(value, column.field_type)
      end
    end
  end

  def format_value(value, field_type)
    case field_type
    when :enum then value.to_s.titleize
    when :datetime, :date then value.respond_to?(:strftime) ? value.strftime('%Y-%m-%d %H:%M:%S') : value.to_s
    else value.to_s
    end
  end

  def create_workbook(cm_model, records, file_path, selected_columns)
    flattened = records.map { |r| CmAdmin::Utils.flatten_hash(r) }
    return if flattened.empty?

    columns = if selected_columns.present?
                selected_columns.compact
              else
                exportable_columns(cm_model).select { |c| flattened.first.keys.include?(c.field_name.to_s) }
              end

    xl = Axlsx::Package.new
    xl.workbook.add_worksheet do |sheet|
      sheet.add_row columns.map(&:header), b: true
      flattened.each { |record| sheet.add_row(columns.map { |col| record[col.field_name.to_s] }) }
      sheet.column_widths(*Array.new(columns.size, 22))
    end
    xl.serialize(file_path)
  end
end

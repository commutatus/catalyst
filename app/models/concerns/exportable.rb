# frozen_string_literal: true

module Exportable
  extend ActiveSupport::Concern
  include ActionView::Helpers::DateHelper
  include ActionView::Helpers::SanitizeHelper
  include CmAdmin::ViewHelpers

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
    if params[:selected_ids].present?
      ids = params[:selected_ids].split(',').map(&:strip).reject(&:blank?)
      records = if records.respond_to?(:where)
                  records.where(id: ids)
                else
                  records.select { |r| ids.include?(r.id.to_s) }
                end
    end
    if records.respond_to?(:includes) && !records.is_a?(Array) && current_action.eager_load_associations.present?
      records = records.includes(current_action.eager_load_associations)
    end

    filter_params = JSON.parse(params[:filters] || '{}')
    filtered_data = if params[:table_source_method].present?
                      records
                    else
                      CmAdmin::Models::Filter.filtered_data(filter_params, records, current_action.filters)
                    end
    if params[:sort_column].present? && filtered_data.respond_to?(:order) && !filtered_data.is_a?(Array)
      filtered_data = sort_export_records(model, filtered_data, params[:sort_column], params[:sort_direction],
                                          params[:sort_datatype])
    end
    selected_columns = get_selected_columns(params[:class_name], params[:action_name],
                                            params[:columns], params[:table_source_method])
    formatted_data = format_records(filtered_data, model, selected_columns, action_name)
    file_path = "#{Rails.root}/tmp/#{model.name}_data_#{DateTime.now.strftime('%Y-%m-%d_%H-%M-%S')}.xlsx"
    create_workbook(model, formatted_data, file_path, selected_columns)
    file_path
  end

  def get_selected_columns(class_name, action_name, columns, table_source_method)
    available_columns = CmAdmin::Model.find_by(name: class_name)&.available_fields&.dig(action_name.to_sym)

    url_column = CmAdmin::Models::Column.new(:_record_url, header: 'URL', exportable: true, field_type: :string) if columns&.include?('_record_url')

    selected = if table_source_method.present?
                 target_table = available_columns.flat_map do |col|
                   next unless col.is_a?(CmAdmin::Models::Row)

                   col.sections.flat_map do |section|
                     section.widgets.select do |widget|
                       widget.is_a?(CmAdmin::Models::Table) && widget.source_method.to_s == table_source_method.to_s
                     end
                   end
                 end.first

                 return [] unless target_table

                 table_columns = target_table.columns.index_by { |col| col.field_name.to_s }
                 columns.map { |column_name| table_columns[column_name] }.compact
               else
                 available_columns&.filter { |col| columns.include?(col.field_name.to_s) && col.exportable }
               end

    export_columns = Array(selected)
    export_columns.unshift(url_column) if url_column.present?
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
            The download link will expire at <strong>#{expires_at.strftime('%H:%M:%S')} UTC</strong> on <strong>#{expires_at.strftime('%B %d, %Y')}.</strong>
          </p>
          <p>Make sure to save the file before the link expires.</p>
        </div>
      HTML
    end
  end

  private

  def sort_export_records(cm_model, records, sort_column, sort_direction, sort_datatype)
    sort_direction = sort_direction.to_s.downcase
    sort_direction = 'asc' unless %w[asc desc].include?(sort_direction)

    sort_config = cm_model.sort_columns.find { |c| c[:column] == sort_column }
    return records unless sort_config

    if sort_config[:sort_with].present?
      return records.send(sort_config[:sort_with], sort_direction)
    end

    sort_datatype = sort_datatype.to_s.upcase
    sort_datatype = 'STRING' unless %w[STRING INTEGER NUMERIC DATE TIMESTAMP].include?(sort_datatype)

    jsonb_column = find_export_jsonb_column(cm_model, sort_column)
    if jsonb_column.present?
      return records.order(
        Arel.sql("CAST(#{cm_model.ar_model.table_name}.#{jsonb_column}->>'#{sort_column}' AS #{sort_datatype}) #{sort_direction} NULLS LAST")
      )
    end

    reflection = find_export_sortable_association(cm_model, sort_column)
    if reflection.present?
      assoc_column = sort_column.to_s.sub("#{reflection.name}_", '')
      records = records.joins(reflection.name)
      assoc_cm_model = CmAdmin::Model.find_by(name: reflection.class_name)
      assoc_jsonb = find_export_jsonb_column(assoc_cm_model, assoc_column)
      if assoc_jsonb.present?
        return records.order(
          Arel.sql("CAST(#{reflection.table_name}.#{assoc_jsonb}->>'#{assoc_column}' AS #{sort_datatype}) #{sort_direction} NULLS LAST")
        )
      end

      if reflection.macro == :has_many
        records = records.select("DISTINCT(#{cm_model.ar_model.table_name}.*), #{reflection.table_name}.#{assoc_column}")
      end

      return records.order("#{reflection.table_name}.#{assoc_column} #{sort_direction} NULLS LAST")
    end

    records.order("#{cm_model.ar_model.table_name}.#{sort_column} #{sort_direction} NULLS LAST")
  end

  def find_export_jsonb_column(cm_model, column_name)
    return unless cm_model.ar_model.column_for_attribute(column_name).present?

    cm_model.ar_model.columns.find do |col|
      col.type == :jsonb && cm_model.ar_model.store_accessor(col.name.to_sym)&.include?(column_name.to_sym)
    end&.name
  end

  def find_export_sortable_association(cm_model, sort_column)
    cm_model.ar_model.reflect_on_all_associations.find do |assoc|
      assoc.macro.in?(%i[belongs_to has_one has_many]) && sort_column.start_with?("#{assoc.name}_")
    end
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

  def format_records(records, model, selected_columns, action_name)
    columns = if selected_columns.present?
                selected_columns
              else
                model.available_fields[action_name.to_sym].select do |f|
                  f.is_a?(CmAdmin::Models::Column)
                end
              end
    column_names = columns.map(&:field_name).map(&:to_s)

    deserialized = CmAdmin::Utils.deserialize_csv_columns(column_names, :as_json_params)
    records_to_process = records.respond_to?(:includes) && !records.is_a?(Array) ? records.includes(deserialized[:include].keys) : records
    has_custom_order = records_to_process.respond_to?(:order_values) && records_to_process.order_values.present?
    iterator = if records_to_process.respond_to?(:find_each) && !records_to_process.is_a?(Array) && !has_custom_order
                 :find_each
               else
                 :each
               end

    records_to_process.send(iterator).map do |record|
      columns.each_with_object({}) do |column, hash|
        if column.field_name.to_s == '_record_url'
          hash[column.field_name] = generate_record_url(record, model)
          next
        end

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

  def generate_record_url(record, model)
    be_url = Rails.application.credentials[:be_url]
    return nil unless be_url.present?

    model_name = model.name.underscore
    record_id = record_identifier(record)
    path = CmAdmin::Engine.routes.url_helpers.send("cm_show_#{model_name}_path", record_id)
    "#{be_url}#{path}"
  rescue StandardError
    nil
  end

  def record_identifier(record)
    if record.respond_to?(:formatted_id) && record.formatted_id.present?
      record.formatted_id
    else
      record.to_param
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

    url_column_index = columns.index { |col| col.field_name.to_s == '_record_url' }

    xl = Axlsx::Package.new
    xl.workbook.add_worksheet do |sheet|
      sheet.add_row columns.map(&:header), b: true
      flattened.each do |record|
        row_data = columns.map { |col| record[col.field_name.to_s] }
        sheet.add_row(row_data)

        if url_column_index && row_data[url_column_index].present?
          cell = sheet.rows.last.cells[url_column_index]
          sheet.add_hyperlink(location: row_data[url_column_index], ref: cell)
        end
      end
      sheet.column_widths(*[22] * columns.size)
    end
    xl.serialize(file_path)
  end
end

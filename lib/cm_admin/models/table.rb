module CmAdmin
  module Models
    class Table
      attr_accessor :source_method, :table_id, :eager_load_associations, :per_page, :columns, :associated_model_name,
                    :display_if, :parent_action_name, :sort_columns, :default_scopes, :title, :description, :ar_model

      def initialize(source_method, parent_action_name, options = {}, &)
        @source_method = source_method
        @parent_action_name = parent_action_name
        @columns = []
        @sort_columns = []
        @default_scopes = []
        @data_source_method = nil
        @ar_model = nil
        set_default_values

        options.each do |key, value|
          send("#{key}=", value) if respond_to?("#{key}=")
        end

        if @default_sort.is_a?(Hash)
          @default_sort_column = @default_sort[:column]
          @default_sort_direction = @default_sort[:direction] || 'desc'
        end

        instance_eval(&) if block_given?
      end

      def set_default_values
        @per_page ||= 20
        @display_if ||= ->(_obj) { true }
        @default_sort ||= nil
        @default_sort_column ||= nil
        @default_sort_direction ||= 'desc'
        @title ||= "#{@source_method.to_s.titleize} Table"
        @table_id = "widget_table_#{"#{@parent_action_name}_#{@source_method}".parameterize.underscore}"
        @eager_load_associations ||= []
      end

      def column(column_name, options = {})
        @columns ||= []
        options[:ar_model] = ar_model if ar_model.present? && !options.key?(:ar_model)
        @columns << CmAdmin::Models::Column.new(column_name, options)
      end

      def paginate(per_page_value)
        @per_page = per_page_value
      end

      # Configure a sortable column for the table.
      # Call once per column to add multiple sort options.
      # @param column [String] the database column name
      # @param display_name [String] the display name for the sort option
      # @param default [Boolean] whether this is the default sort column
      # @param default_direction [String] ('asc') default sort direction ('asc' or 'desc')
      # @example Sortable columns
      #   sort column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc'
      #   sort column: 'updated_at', display_name: 'Updated At'
      def sort(column:, display_name: nil, default: false, default_direction: nil,
               datatype: nil, sort_with: nil, display_if: nil)
        @sort_columns ||= []
        return if @sort_columns.find { |col| col.column == column }

        @sort_columns << CmAdmin::Models::Sort.new(column:, display_name:, default:, default_direction:,
                                                   datatype:, sort_with:, display_if:)
      end
    end
  end
end

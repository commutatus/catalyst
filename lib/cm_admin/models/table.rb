module CmAdmin
  module Models
    class Table
      attr_accessor :source_method, :table_id, :eager_load_associations, :per_page, :columns, :associated_model_name,
                    :display_if, :parent_action_name, :default_sort, :sort_columns, :default_sort_column, :default_sort_direction,
                    :default_scopes, :title, :description, :ar_model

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

      def effective_sort_column(ar_object, requested_column = nil)
        visible_columns = @sort_columns.select { |c| c[:display_if].call(ar_object) }
        if requested_column.present?
          requested_hash = visible_columns.find { |c| c[:column] == requested_column }
          return requested_column if requested_hash
        end
        default_hash = visible_columns.find { |c| c[:column] == @default_sort_column }
        @default_sort_column if default_hash
      end

      # Configure sortable columns for table
      # @param columns [Array] the array of hash for column and display name
      # @option columns [String] :column the database column name
      # @option columns [String] :display_name the display name for the sort option
      # @option columns [Boolean] :default whether this is the default sort column
      # @option columns [String] :default_direction ('desc') default sort direction ('asc' or 'desc')
      # @example Sortable Columns
      #   sortable_columns [
      #     { column: 'created_at', display_name: 'Created At', default: true, default_direction: 'desc' },
      #     { column: 'updated_at', display_name: 'Updated At' }
      #   ]
      def sortable_columns(columns)
        @sort_columns = columns.map do |column|
          column[:display_if] ||= ->(_arg) { true }
          column
        end

        default_column = @sort_columns.filter do |column|
          column.key?(:default) || column.key?(:default_direction)
        end

        raise ArgumentError, 'only one column can be default' if default_column.size > 1

        return unless default_column.present?

        default_column = default_column.first
        @default_sort_column = default_column[:column]
        @default_sort_direction = default_column[:default_direction] || 'desc'
      end
    end
  end
end

require_relative 'utils/table_context'
module CmAdmin
    module Models
      class Table        
        attr_accessor :table_name, :table_id, :eager_load, :default_sort_column, :default_sort_direction,
                      :filters, :per_page, :columns, :associated_model_name, :display_if, :parent_action_name, :scopes
                      
        def initialize(table_name, parent_action_name, options = {}, &block)
          @table_name = table_name
          @parent_action_name = parent_action_name
          @columns = []
          @filters = []
          set_default_values
                        
          options.each do |key, value|
            if respond_to?("#{key}=")
              send("#{key}=", value)
            end
          end
          
          # Execute the block to allow DSL methods like column, filter, etc.
          instance_eval(&block) if block_given?
        end

        def set_default_values
          @default_sort_column ||= 'created_at'
          @default_sort_direction ||= 'desc'
          @per_page ||= 10
          @display_if ||= ->(_obj) { true }
          @scopes ||= []
          # Generate a deterministic table_id based on table_name and parent_action_name
          # This ensures the same table always gets the same ID across requests
          identifier = "#{@parent_action_name}_#{@table_name}".parameterize.underscore
          @table_id = "widget_table_#{identifier}"
          @eager_load ||= []
        end

        def column(column_name, options = {})
          @columns ||= []
          @columns << CmAdmin::Models::Column.new(column_name, options)
        end
        
        def filter(field_name, filter_type, options = {})
          @filters ||= []
          @filters << CmAdmin::Models::Filter.new(
            db_column_name: field_name,
            filter_type: filter_type,
            options: options
          )
        end
        
        def paginate(per_page_value)
          @per_page = per_page_value
        end
        
        def sort(column, direction = 'asc')
          @default_sort_column = column.to_s
          @default_sort_direction = direction.to_s
        end
        
        def scope(*scope_names)
          @scopes ||= []
          @scopes.concat(scope_names.map(&:to_sym))
        end

        def fetch_data(params, user, records)
          if @filters.present?
            records = filter_records(records, params)
          end
          
          sort_column = params[:sort_column] || @default_sort_column
          sort_direction = params[:sort_direction] || @default_sort_direction
          if sort_column.present?
            records = sort_records(records, sort_column, sort_direction)
          end
          
          # Apply pagination
          page = params[:page] || 1
          per_page = params[:per_page] || @per_page
          
          result = OpenStruct.new
          
          # Simple pagination logic
          total = records.count
          offset = (page.to_i - 1) * per_page.to_i
          limit = per_page.to_i
          
          result.data = records.offset(offset).limit(limit)
          result.pagy = OpenStruct.new(
            page: page.to_i,
            items: per_page.to_i,
            pages: (total / per_page.to_f).ceil,
            count: total
          )
          
          result
        end
        
        def filter_records(records, params)
          return records unless params[:filters].present?
          
          # Use the existing Filter.filtered_data method from cm_admin
          CmAdmin::Models::Filter.filtered_data(params[:filters], records, @filters)
        end

        def sort_records(records, sort_column, sort_direction)
          if records.column_names.include?(sort_column)
            records.order("#{sort_column} #{sort_direction}")
          else
            records
          end
        end
      end
    end
  end
require_relative 'utils/table_context'
module CmAdmin
    module Models
      class Table        
        attr_accessor :table_name, :table_id, :eager_load, :per_page, :columns, :associated_model_name, :display_if, :parent_action_name
                      
        def initialize(table_name, parent_action_name, options = {}, &block)
          @table_name = table_name
          @parent_action_name = parent_action_name
          @columns = []
          set_default_values
                        
          options.each do |key, value|
            if respond_to?("#{key}=")
              send("#{key}=", value)
            end
          end
          
          # Execute the block to allow DSL methods like column
          instance_eval(&block) if block_given?
        end

        def set_default_values
          @per_page ||= 10
          @display_if ||= ->(_obj) { true }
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
        
        def paginate(per_page_value)
          @per_page = per_page_value
        end
      end
    end
  end
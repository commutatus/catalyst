module CmAdmin
    module Models
        module Utils
            class TableContext
                def initialize(options)
                  @options = options
                  @options[:columns] ||= []
                  @options[:filters] ||= []
                end
    
                def column(field, opts = {})
                  column_config = { field: field }
                  column_config[:sortable] = opts[:sortable].nil? ? true : opts[:sortable]
                  column_config[:field_type] = opts[:field_type] if opts[:field_type]
                  column_config[:label] = opts[:header] if opts[:header]
      
                  @options[:columns] << column_config
                end
    
                def filter(field, type = :text, opts = {})
                  filter = CmAdmin::Models::Filter.new(
                    db_column_name: field,
                    filter_type: type,
                    options: {
                        display_name: opts[:display_name] || field.to_s.humanize,
                        helper_method: opts[:helper_method],
                        placeholder: opts[:placeholder]
                    }
                  )
      
                  @options[:filters] << filter
                end
    
                def sort(column, direction = 'asc')
                  @options[:default_sort_column] = column
                  @options[:default_sort_direction] = direction
                end
    
                def paginate(per_page = 10)
                  @options[:per_page] = per_page
                end
    
                def scope(*scopes)
                  @options[:scopes] = scopes
                end
            end
        end
    end
end
  
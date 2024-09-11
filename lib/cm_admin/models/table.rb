module CmAdmin
  module Models
    class Table
        attr_accessor :name, :display_if, :model, :html_attrs, :column_fields

        def initialize(name, attributes = {})
            @name = name
            set_default_values
            attributes.each do |key, value|
                send("#{key}=", value)
            end
        end

        def set_default_values 
            @display_if = ->(arg) { true }
            @html_attrs = {}
            @column_fields = []
        end

        def column(field_name, options = {})
            @column_fields << CmAdmin::Models::Column.new(field_name, options)
        end
    end
end
end
        
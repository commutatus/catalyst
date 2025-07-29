module CmAdmin
  module Models
    class Widget
      Component = Struct.new(:type, :chart_type, :title, :data, :value, :description, :options, keyword_init: true)

      attr_accessor :name, :components, :options, :sections

      def initialize(name, options = {})
        @name = name
        @options = options || {}
        @components = []
        @sections = []
        @enabled = options.fetch(:enabled, true)
      end

      def cm_section(title, options = {}, &block)
        section = { title: title, options: options, components: [] }
        
        # Store the current context to restore later
        current_components = @components
        @components = section[:components]
        
        # Execute block in context of this section
        instance_eval(&block) if block_given?
        
        # Restore context and save section
        @components = current_components
        @sections << section
        
        section
      end

      def metric(title, options = {})
        value = options.delete(:value)
        
        component = Component.new(
          type: :metric, 
          title: title, 
          value: value,
          description: options.delete(:description),
          options: options
        )
        @components << component
        component
      end

      def chart(title, options = {})
        type = options.delete(:type) || :line
        data = options.delete(:data)
        
        component = Component.new(
          type: :chart, 
          chart_type: type, 
          title: title, 
          data: data,
          options: options
        )
        @components << component
        component
      end

      def summary(options = {})
        component = { type: :summary, options: options }
        @components << component
        component
      end

      def change_over_period(data)
        component = { type: :change_over_period, data: data }
        @components << component
        component
      end

      def table(title, options = {})
        data = options.delete(:data)
        
        component = { 
          type: :table, 
          title: title, 
          data: data,
          options: options 
        }
        
        @components << component
        component
      end
    end
  end
end

module CmAdmin
  module Models
    module Actions
      module Blocks
        extend ActiveSupport::Concern

        included do
          attr_accessor :title
        end

        def set_layout(name)
          self.layout = name
        end

        def set_partial(name)
          self.partial = name
        end

        def set_title(name)
          self.title = name
        end

        def chart(title, type:, data:, options: {})
          component = CmAdmin::Models::Component.new(:chart, title: title, chart_type: type, data: data, options: options)
          add_component(component)
        end

        def metric(title, value:, options: {})
          component = CmAdmin::Models::Component.new(:metric, title: title, value: value, options: options)
          add_component(component)
        end

        # Add capability to store dashboard blocks
        def add_dashboard_block(block)
          @dashboard_blocks ||= []
          @dashboard_blocks << block
        end

        # Get all dashboard blocks for this action
        def dashboard_blocks
          @dashboard_blocks || []
        end
      end
    end
  end
end

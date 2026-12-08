module Catalyst
  module Models
    class Alert
      attr_accessor :header, :body, :type, :icon_name, :partial, :display_if, :html_attrs, :partial_locals

      def initialize(attributes = {})
        set_default_values
        attributes.each do |key, value|
          send(:"#{key}=", value)
        end
      end

      def set_default_values
        self.header = nil
        self.body = nil
        self.type = :info
        self.icon_name = nil
        self.partial = nil
        self.display_if = ->(_args) { true }
        self.html_attrs = {}
        self.partial_locals = {}
      end
    end
  end
end

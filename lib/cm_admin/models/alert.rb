module CmAdmin
  module Models
    class Alert
      attr_accessor :message_header, :message_body, :message_type, :display_if, :html_attrs

      def initialize(message_header, message_body, message_type, display_if: nil, html_attrs: {}, &block)
        @message_header = message_header
        @message_body = message_body
        @message_type = message_type
        @display_if = display_if || ->(arg) { true }
        @html_attrs = html_attrs
        instance_eval(&block) if block_given?
      end
    end
  end
end

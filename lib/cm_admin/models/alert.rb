module CmAdmin
  module Models
    class Alert
      attr_accessor :header, :body, :type, :partial, :display_if, :html_attrs

      def initialize(header, body, type, partial: nil, display_if: nil, html_attrs: {})
        @header = header
        @body = body
        @type = type
        @partial = partial
        @display_if = display_if || ->(_arg) { true }
        @html_attrs = html_attrs
      end
    end
  end
end

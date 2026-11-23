require "nokogiri"

module Catalyst
  module Testing
    # What an action's modal or form page shows before it is submitted.
    class ActionModal
      attr_reader :cm_model, :action, :response

      def initialize(cm_model, action, response)
        @cm_model = cm_model
        @action = action
        @response = response
      end

      def document = @document ||= Nokogiri::HTML5(response.body.to_s.gsub(%r{</?template>}, ""))

      def title = root.at_css(".dialog-title, .modal-title, h1, h2, h3, h4, h5")&.text&.squish

      def text = root.text.squish

      def field_names
        key = cm_model.name.underscore
        root.css("[name^='#{key}[']").map { |input| input["name"][/\A#{Regexp.escape(key)}\[([^\]]+)\]/, 1] }.uniq
      end

      def to_s = text

      private

      # A form page is a whole layout; only its form part is the action's own content.
      def root
        document.at_css(".form-page") || document.at_css(".dialog, [role='dialog']") || document.at_css("body")
      end
    end
  end
end

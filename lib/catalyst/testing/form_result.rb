require "nokogiri"

module Catalyst
  module Testing
    # The outcome of submitting a new or edit form. A form that fails validation is rendered again with a
    # 200, so the result reads the record and the errors the page shows.
    class FormResult
      attr_reader :ct_model, :action, :response, :record

      def initialize(ct_model, action, response, record)
        @ct_model = ct_model
        @action = action
        @response = response
        @record = record
      end

      def document = @document ||= Nokogiri::HTML5(response.body.to_s)

      def saved? = response.redirect? && !denied? && error_messages.empty?

      alias_method :succeeded?, :saved?

      def denied? = response.redirect? && response.location.to_s.include?(Paths.access_denied)

      def error_messages = document.css(".flag-alert .alert-banner-text li").map { |item| item.text.squish }

      # The messages for one attribute, without the attribute's name: "can't be blank".
      def error_messages_for(attribute)
        return error_messages if attribute.to_s == "base"

        attribute_labels(attribute).flat_map do |label|
          error_messages.select { |message| message.start_with?("#{label} ") }.map { |message| message.delete_prefix("#{label} ") }
        end.uniq
      end

      def label = "#{ct_model.name} action :#{action.name}"

      def outcome
        return "it was saved" if saved?
        return "it was denied to the signed-in user" if denied?
        return "it failed with #{error_messages.map(&:inspect).join(", ")}" if error_messages.any?

        "it was not saved (#{response.status} response)"
      end

      private

      # A belongs_to error is reported on the association (:user) while the form field is the key (:user_id).
      def attribute_labels(attribute)
        names = [attribute.to_s, attribute.to_s.delete_suffix("_id")].uniq
        names.map { |name| ct_model.ar_model.human_attribute_name(name) }.uniq
      end
    end
  end
end

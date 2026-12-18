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

      def saved? = response.redirect? && !denied? && !signed_out? && error_messages.empty?

      alias_method :succeeded?, :saved?

      def denied? = response.redirect? && response.location.to_s.include?(Paths.access_denied)

      def signed_out? = Testing.sign_in_redirect?(response)

      def error_messages = document.css(".flag-alert .alert-banner-text li").map { |item| item.text.squish }

      # The messages for one attribute, without the attribute's name: "can't be blank". :base gets the
      # messages that start with no attribute's name.
      def error_messages_for(attribute)
        return error_messages.select { |message| label_of(message).nil? } if attribute.to_s == "base"

        labels = attribute_labels(attribute)
        error_messages.filter_map do |message|
          label = label_of(message, labels)
          if labels.include?(label)
            message.delete_prefix("#{label} ")
          end
        end.uniq
      end

      def label = "#{ct_model.name} action :#{action.name}"

      def outcome
        return "it was saved" if saved?
        return "it was denied to the signed-in user" if denied?
        return "it was redirected to the sign-in page (nobody is signed in)" if signed_out?
        return "it failed with #{error_messages.map(&:inspect).join(", ")}" if error_messages.any?

        "it was not saved (#{response.status} response)"
      end

      private

      # A belongs_to error is reported on the association (:user) while the form field is the key (:user_id).
      def attribute_labels(attribute)
        names = [attribute.to_s, attribute.to_s.delete_suffix("_id")].uniq
        names.map { |name| ct_model.ar_model.human_attribute_name(name) }.uniq
      end

      # The longest attribute name a message starts with, so "Name prefix can't be blank" belongs to
      # :name_prefix and not to :name.
      def label_of(message, extra_labels = [])
        (known_labels | extra_labels).select { |label| message.start_with?("#{label} ") }.max_by(&:length)
      end

      def known_labels
        @known_labels ||= begin
          klass = ct_model.ar_model
          names = klass.attribute_names + klass.reflect_on_all_associations.map { |reflection| reflection.name.to_s } + validated_names(klass)
          names.flat_map { |name| attribute_labels(name) }.uniq
        end
      end

      # Validated virtual attributes are not columns. A confirmation error goes on :password_confirmation
      # while its validator is declared on :password.
      def validated_names(klass)
        klass.validators.flat_map do |validator|
          suffix = validator.is_a?(ActiveModel::Validations::ConfirmationValidator) ? "_confirmation" : ""
          validator.attributes.map { |name| "#{name}#{suffix}" }
        end
      end
    end
  end
end

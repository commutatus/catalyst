require "rspec/expectations"

module Catalyst
  module Testing
    module Matchers
      extend RSpec::Matchers::DSL

      # expect(catalyst_create(Invoice, total: 100)).to create_record(Invoice).with(total: 100)
      matcher :create_record do |model|
        match do |result|
          klass = Catalyst::Testing::Dsl.model(model).ar_model
          @mismatches = (@attributes || {}).filter_map do |name, expected|
            actual = result.record&.public_send(name)
            [name, expected, actual] unless values_match?(expected, actual)
          end
          result.saved? && result.record.is_a?(klass) && @mismatches.empty?
        end

        chain(:with) { |attributes| @attributes = attributes }

        failure_message do |result|
          name = Catalyst::Testing::Dsl.model(model).name
          next "expected a #{name} to be created, but #{result.outcome}" unless result.saved? && result.record

          differences = @mismatches.map { |attribute, expected, actual| "#{attribute}: expected #{expected.inspect}, got #{actual.inspect}" }
          "expected the created #{name} to have the given attributes, but #{differences.join("; ")}"
        end

        failure_message_when_negated do |result|
          "expected no #{Catalyst::Testing::Dsl.model(model).name} to be created, but record #{result.record&.id} was"
        end
      end

      # expect(result).to have_validation_error(:email, "can't be blank")
      matcher :have_validation_error do |attribute, message|
        match do |result|
          @messages = result.error_messages_for(attribute)
          next @messages.any? if message.nil?

          catalyst_message_match?(message, @messages)
        end

        failure_message do |result|
          expectation = "expected a validation error on :#{attribute}#{" saying #{message.inspect}" if message}"
          next "#{expectation}, but #{result.outcome}" if result.error_messages.empty?

          "#{expectation}, but the form showed #{result.error_messages.map(&:inspect).join(", ")}"
        end

        failure_message_when_negated do
          "expected no validation error on :#{attribute}#{" saying #{message.inspect}" if message}, but the form showed #{@messages.map(&:inspect).join(", ")}"
        end
      end

      # expect(catalyst_form(Invoice, :new)).to have_form_field(:discount), with .hidden or .disabled
      matcher :have_form_field do |name|
        match do |form|
          field = form.declared_field!(name)
          next form.hidden?(field) if @variant == :hidden
          next form.disabled?(field) if @variant == :disabled

          form.field?(field) && !form.hidden?(field)
        end

        chain(:hidden) { @variant = :hidden }
        chain(:disabled) { @variant = :disabled }

        failure_message do |form|
          rendered = form.field_names.map { |field| ":#{field}" }.join(", ").presence || "no fields"
          "expected the #{form.cm_model.name} #{form.action.name} form to have #{[@variant, "field"].compact.join(" ")} :#{name}, but it renders #{rendered}"
        end

        failure_message_when_negated do |form|
          "expected the #{form.cm_model.name} #{form.action.name} form not to have #{[@variant, "field"].compact.join(" ")} :#{name}, but it does"
        end
      end
    end
  end
end

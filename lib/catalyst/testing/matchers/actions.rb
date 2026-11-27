require "rspec/expectations"

module Catalyst
  module Testing
    module Matchers
      extend RSpec::Matchers::DSL

      define_method(:catalyst_message_match?) do |expected, messages|
        messages.any? { |message| expected.is_a?(Regexp) ? expected.match?(message) : message.include?(expected.to_s) }
      end

      matcher :succeed do
        match(&:succeeded?)

        failure_message { |result| "expected #{result.label} to succeed, but #{result.outcome}" }

        failure_message_when_negated { |result| "expected #{result.label} not to succeed, but it did" }
      end

      matcher :fail_with do |expected|
        match { |result| result.failed? && catalyst_message_match?(expected, result.error_messages) }

        failure_message { |result| "expected #{result.label} to fail with #{expected.inspect}, but #{result.outcome}" }

        failure_message_when_negated { |result| "expected #{result.label} not to fail with #{expected.inspect}, but it did" }
      end

      matcher :fail_for do |record|
        match do |result|
          next false unless result.failed_for?(record)

          @message.nil? || catalyst_message_match?(@message, result.error_messages_for(record))
        end

        chain(:with_message) { |message| @message = message }

        failure_message do |result|
          expectation = "expected #{result.label} to fail for record #{record.id}#{" with #{@message.inspect}" if @message}"
          next "#{expectation}, but #{result.outcome}" unless result.failed_for?(record)

          "#{expectation}, but it failed for that record with #{result.error_messages_for(record).map(&:inspect).join(", ")}"
        end

        failure_message_when_negated { |result| "expected #{result.label} not to fail for record #{record.id}, but it did" }
      end

      matcher :offer_action do |action_name|
        match do |record|
          ct_model = Catalyst::Testing::Dsl.model(record)
          Catalyst::Testing::OfferedActions.checkable!(ct_model, Catalyst::Testing::Dsl.action(ct_model, action_name))
          @offered = catalyst_offered_actions(record, as: @user)
          @offered.include?(action_name.to_s)
        end

        chain(:to) { |user| @user = user }

        failure_message do |record|
          offered = @offered.map { |name| ":#{name}" }.join(", ").presence || "no actions"
          "expected #{record.class.name} #{record.id} to offer action :#{action_name}, but it offers #{offered}"
        end

        failure_message_when_negated do |record|
          "expected #{record.class.name} #{record.id} not to offer action :#{action_name}, but it does"
        end
      end
    end
  end
end

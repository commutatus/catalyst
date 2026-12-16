require "rspec/expectations"

module Catalyst
  module Testing
    module Matchers
      extend RSpec::Matchers::DSL

      # expect(user).to be_allowed_to(:edit, invoice) / be_allowed_to(:index, Invoice)
      matcher :be_allowed_to do |action_name, target|
        match do |user|
          raise ArgumentError, "be_allowed_to needs a record or a model: be_allowed_to(:#{action_name}, record)" if target.nil?

          @outcome = catalyst_access(target, action_name, as: user)
          @outcome == :allowed
        end

        # A crash doesn't show that the user was kept out, so it fails the negated form too.
        match_when_negated do |user|
          raise ArgumentError, "be_allowed_to needs a record or a model: be_allowed_to(:#{action_name}, record)" if target.nil?

          @outcome = catalyst_access(target, action_name, as: user)
          @outcome != :allowed && @outcome != :error
        end

        failure_message do
          "expected the user to be allowed to #{action_name} #{catalyst_target_label(target)}, but the request was #{catalyst_outcome_label(@outcome)}"
        end

        failure_message_when_negated do
          "expected the user not to be allowed to #{action_name} #{catalyst_target_label(target)}, but the request #{(@outcome == :error) ? "was #{catalyst_outcome_label(@outcome)}" : "went through"}"
        end
      end

      # expect(catalyst_index(Invoice, as: viewer)).to be_denied, or any helper result or response.
      matcher :be_denied do
        match do |subject|
          response = subject.respond_to?(:response) ? subject.response : subject
          @status = response.status
          @location = response.location
          response.redirect? && @location.to_s.include?(Catalyst::Testing::Paths.access_denied)
        end

        failure_message do
          "expected the request to be denied, but it returned #{@status}#{" redirecting to #{@location}" if @location}"
        end

        failure_message_when_negated { "expected the request not to be denied, but it was sent to the access-denied page" }
      end

      define_method(:catalyst_target_label) do |target|
        target.is_a?(ActiveRecord::Base) ? "#{target.class.name} #{target.id}" : target.to_s
      end

      define_method(:catalyst_outcome_label) do |outcome|
        {not_found: "not found (the record is outside the user's policy scope)",
         unauthenticated: "redirected to the sign-in page (nobody is signed in)",
         error: "a server error (the action raised)"}.fetch(outcome, "denied")
      end
    end
  end
end

require "active_support/concern"
require "catalyst/testing/helpers"
require "catalyst/testing/error_collector"
require "catalyst/testing/matchers"

module Catalyst
  module Testing
    # Everything a request spec needs to test the admin panel: the helpers, the matchers, a signed-out
    # session after each example, and a failure when Catalyst rescued and reported an error.
    #
    # `require "catalyst/testing/rspec"` includes it into every `type: :request` group. An example or
    # group that expects Catalyst to report an error opts out of that check with `catalyst_errors: :allow`.
    module RequestHelpers
      extend ActiveSupport::Concern

      include Helpers
      include Matchers

      ALLOW_ERRORS = :allow

      # Groups defined before the require cannot be given the helpers any more, so a require that sits in
      # one spec file instead of rails_helper.rb would cover only the files loaded after it.
      def self.warn_if_required_late(example_groups)
        return unless example_groups.any? { |group| group.metadata[:type] == :request }

        warn "[catalyst] catalyst/testing/rspec was required after request specs were already defined, so those " \
          "specs do not have the Catalyst helpers. Require it in spec/rails_helper.rb instead."
      end

      included do
        before do
          @catalyst_error_collector = ErrorCollector.new(source: Catalyst::ERROR_SOURCE).start
        end

        after do |example|
          Warden.test_reset!
          collector = @catalyst_error_collector
          collector.stop
          next if example.metadata[:catalyst_errors] == ALLOW_ERRORS

          expect(collector.errors).to be_empty,
            "Catalyst rescued and reported an error during this example:\n#{collector.summary}\n" \
            "If the example expects that, tag it with `catalyst_errors: :allow`."
        end
      end
    end
  end
end

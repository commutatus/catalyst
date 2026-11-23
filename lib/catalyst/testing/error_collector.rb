module Catalyst
  module Testing
    # Catalyst rescues a failing column or field, renders "ERR: Contact Support" and reports the
    # error, so the response is still a 200. Collecting the reports is what makes those fail.
    class ErrorCollector
      attr_reader :errors

      def initialize(source: nil)
        @source = source
        @errors = []
      end

      def report(error, source: nil, **)
        @errors << error if @source.nil? || source == @source
      end

      def start
        Rails.error.subscribe(self)
        self
      end

      def stop
        Rails.error.unsubscribe(self)
        errors
      end

      def summary = errors.map { |error| "#{error.class}: #{error.message}" }.join("\n")
    end
  end
end

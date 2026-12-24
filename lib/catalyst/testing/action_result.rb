module Catalyst
  module Testing
    # The outcome of a custom or bulk action, taken from the engine's action notification rather than the
    # response: a failing action still redirects, with the error in a flash or a modal alert.
    class ActionResult
      # Errors that come from a mistake in the code. Any other error may be the action refusing the record.
      CRASHES = [
        NameError, TypeError, ArgumentError, IndexError, ZeroDivisionError, FrozenError, ActiveRecord::StatementInvalid,
        ActiveRecord::RecordNotFound, ActiveRecord::AssociationTypeMismatch, ActionView::Template::Error,
        ActionController::UrlGenerationError
      ].freeze

      attr_reader :ct_model, :action, :event, :response

      def initialize(ct_model, action, event, response, failed_queries: [])
        @ct_model = ct_model
        @action = action
        @event = event
        @response = response
        @failed_queries = failed_queries
      end

      def ran? = !event.nil?

      def succeeded? = ran? && failed_ids.empty? && errors.empty?

      def failed? = ran? && !succeeded?

      def succeeded_ids = Array(event&.fetch(:succeeded_ids))

      def failed_ids = Array(event&.fetch(:failed_ids))

      def errors = Array(event&.fetch(:errors))

      # The mistakes in the action's code, which Catalyst shows to the user as an error alert. A failed query breaks the
      # transaction a spec runs in, so the action may end in a 500 that only the query itself explains.
      def crashes
        return @failed_queries.first(1) unless ran?

        errors.filter_map { |error| error[:exception] }.select { |exception| CRASHES.any? { |type| type === exception } }
      end

      def error_messages = errors.map { |error| error[:message].to_s }

      def error_messages_for(record)
        id = record.respond_to?(:id) ? record.id : record
        errors.select { |error| error[:ids].map(&:to_s).include?(id.to_s) }.map { |error| error[:message].to_s }
      end

      def failed_for?(record) = failed_ids.map(&:to_s).include?((record.respond_to?(:id) ? record.id : record).to_s)

      def denied? = Paths.denied?(response)

      def label = "#{ct_model.name} action :#{action.name}"

      def outcome
        return "it succeeded" if succeeded?
        return "it failed with #{error_messages.map(&:inspect).join(", ").presence || "no message"}" if ran?
        return "it was denied to the signed-in user" if denied?

        "it did not run (#{response.status} response)"
      end
    end
  end
end

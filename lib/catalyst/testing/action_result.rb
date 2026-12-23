module Catalyst
  module Testing
    # The outcome of a custom or bulk action, taken from the engine's action notification rather than the
    # response: a failing action still redirects, with the error in a flash or a modal alert.
    class ActionResult
      attr_reader :ct_model, :action, :event, :response

      def initialize(ct_model, action, event, response)
        @ct_model = ct_model
        @action = action
        @event = event
        @response = response
      end

      def ran? = !event.nil?

      def succeeded? = ran? && failed_ids.empty? && errors.empty?

      def failed? = ran? && !succeeded?

      def succeeded_ids = Array(event&.fetch(:succeeded_ids))

      def failed_ids = Array(event&.fetch(:failed_ids))

      def errors = Array(event&.fetch(:errors))

      # The exceptions the action raised, which Catalyst shows to the user as an error alert.
      def exceptions = errors.filter_map { |error| error[:exception] }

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

module Catalyst::Api
  module SupportTickets
    class SyncComment
      def self.call(params)
        new(params).call
      end

      def initialize(params)
        @params = params
      end

      def call
        contract = ::Catalyst::Api::Comments::CreateContract.new
        result = contract.call(params.as_json)
        return failure(::Catalyst::Api::ContractErrorFormatter.format_contract_errors(result.errors.to_h)) if result.failure?

        comment = ::Catalyst::Comments::Create.call(result.to_h)
        return failure("Not found", :not_found) if comment.nil?
        return failure(comment.errors.full_messages.join(", ")) if comment.errors.any?

        {success: true, record: comment, error: nil, http_status: :ok}
      end

      private

      attr_reader :params

      def failure(error, http_status = :unprocessable_entity)
        {success: false, record: nil, error:, http_status:}
      end
    end
  end
end

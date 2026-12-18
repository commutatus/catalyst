module Catalyst
  module Auth
    class RequestOtp
      def self.call(identifier:)
        new(identifier:).call
      end

      def initialize(identifier:)
        @identifier = identifier
      end

      def call
        user = Catalyst.config.user_lookup.call(identifier)
        return failure(["User not found."]) unless user&.can_access_admin_panel?

        otp_request = begin
          ::Catalyst::OtpRequest.generate!(user:, delivery_channel: ::Catalyst::OtpRequest.delivery_channel_for(identifier))
        rescue ActiveRecord::RecordInvalid => e
          e.record
        end
        return {success: false, user: nil, otp_request:, errors: otp_request.errors.full_messages} if otp_request.errors.any?

        {success: true, user:, otp_request:, errors: []}
      end

      private

      attr_reader :identifier

      def failure(errors)
        {success: false, user: nil, otp_request: nil, errors:}
      end
    end
  end
end

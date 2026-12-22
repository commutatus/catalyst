module Catalyst
  module Auth
    class AuthenticateOtp
      def self.call(identifier:, otp:)
        new(identifier:, otp:).call
      end

      def initialize(identifier:, otp:)
        @identifier = identifier
        @otp = otp
      end

      def call
        user = Catalyst.config.user_lookup.call(identifier)
        return failure unless user&.can_access_admin_panel? && ::Catalyst::OtpRequest.verify?(user:, otp:)

        {success: true, user:, errors: []}
      end

      private

      attr_reader :identifier, :otp

      def failure
        {success: false, user: nil, errors: ["Invalid OTP"]}
      end
    end
  end
end

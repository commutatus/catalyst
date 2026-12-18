module Catalyst
  module Auth
    class AuthenticatePassword
      def self.call(identifier:, password:)
        new(identifier:, password:).call
      end

      def initialize(identifier:, password:)
        @identifier = identifier
        @password = password
      end

      def call
        user = Catalyst.config.user_lookup.call(identifier)
        return failure unless user&.can_access_admin_panel? && user.valid_password?(password)

        {success: true, user:, errors: []}
      end

      private

      attr_reader :identifier, :password

      def failure
        {success: false, user: nil, errors: ["Invalid password"]}
      end
    end
  end
end

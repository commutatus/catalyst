module CmAdmin
  module Mcp
    class TokenAuthenticator
      def self.call(token:)
        new(token:).call
      end

      def initialize(token:)
        @token = token
      end

      def call
        return failure if token.blank?

        api_token = ::ApiToken.where(token_type: :pat)
          .where("expires_at IS NULL OR expires_at > ?", Time.current)
          .find_by(token:)
        return failure unless api_token

        {success: true, api_token:, errors: []}
      end

      private

      attr_reader :token

      def failure
        {success: false, api_token: nil, errors: ["Invalid or expired token"]}
      end
    end
  end
end

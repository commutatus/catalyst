module CmAdmin
  module DeliveryProviders
    class Gupshup
      GUPSHUP_API_URL = 'https://api.gupshup.io/sm/api/v1/template/msg'.freeze

      def initialize(api_key: nil, source: nil, template_name: nil)
        creds = Rails.application.credentials.dig(:gupshup) || {}
        @api_key = api_key || creds[:api_key]
        @source = source || creds[:source]
        @template_name = template_name || creds[:otp_template]
      end

      def deliver(user:, otp:)
        phone_number = user.phone_number
        raise 'User does not have a phone_number' if phone_number.blank?

        send_whatsapp_message(phone_number, otp)
      end

      private

      def send_whatsapp_message(phone_number, otp)
        uri = URI(GUPSHUP_API_URL)
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = true
        http.open_timeout = 10
        http.read_timeout = 15

        request = Net::HTTP::Post.new(uri)
        request['Authorization'] = @api_key
        request.set_form_data({
          'channel' => 'whatsapp',
          'source' => @source,
          'destination' => phone_number,
          'template' => @template_name,
          'templateParams' => "{\"otp\":\"#{otp}\"}"
        })

        response = http.request(request)
        unless response.is_a?(Net::HTTPSuccess)
          Rails.logger.error("Gupshup WhatsApp delivery failed: #{response.code} - #{response.body}")
        end
        response
      end
    end
  end
end

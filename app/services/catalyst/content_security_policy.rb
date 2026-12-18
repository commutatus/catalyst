module Catalyst
  # Builds the Content-Security-Policy for Catalyst's pages. Host apps add their own sources with
  # `config.content_security_policy_sources`.
  class ContentSecurityPolicy
    # The kit script downloads its icons from the second host.
    FONT_AWESOME_KIT = "https://kit.fontawesome.com".freeze
    FONT_AWESOME_ICONS = "https://ka-p.fontawesome.com".freeze
    GOOGLE_TAG_MANAGER = "https://www.googletagmanager.com".freeze
    GOOGLE_ANALYTICS = %w[https://*.google-analytics.com https://*.analytics.google.com].freeze
    # Looks up the visitor's country for phone fields.
    COUNTRY_LOOKUP = "https://ipapi.co".freeze

    class << self
      def build
        new.build
      end

      # Where browsers load and upload Active Storage files, or nil when the app serves them itself.
      def storage_origin
        service = ActiveStorage::Blob.service
        return @storage_origin if defined?(@storage_service) && @storage_service.equal?(service)

        @storage_service = service
        @storage_origin = find_storage_origin(service)
      end

      def origin(url)
        uri = URI.parse(url.to_s.sub(%r{\A//}, "https://"))
        return unless uri.is_a?(URI::HTTP) && uri.host.present?

        (uri.port == uri.default_port) ? "#{uri.scheme}://#{uri.host}" : "#{uri.scheme}://#{uri.host}:#{uri.port}"
      rescue URI::InvalidURIError
        nil
      end

      private

      def find_storage_origin(service)
        service = service.primary if service.respond_to?(:primary)
        return if service.respond_to?(:path_for) # Only the disk service has file paths.

        origin(service.url_for_direct_upload("csp", expires_in: 1.minute, content_type: "text/plain", content_length: 0, checksum: ""))
      rescue => e
        Rails.logger.warn("Catalyst: could not find the storage host for the Content-Security-Policy: #{e.class}. " \
          "Add it to config.content_security_policy_sources.")
        nil
      end
    end

    def build
      policy = ActionDispatch::ContentSecurityPolicy.new
      sources.each { |directive, values| policy.public_send(directive, *values.compact.uniq) }
      policy
    end

    private

    def sources
      host_sources = Catalyst.config.content_security_policy_sources.to_h.transform_keys(&:to_sym)
      default_sources.merge(host_sources) { |_directive, defaults, added| (defaults - [:none]) + Array(added) }
        .transform_values { |values| Array(values) }
    end

    def default_sources
      {
        default_src: [:self],
        script_src: [:self, asset_origin, FONT_AWESOME_KIT, *tag_manager],
        style_src: [:self, :unsafe_inline, asset_origin],
        font_src: [:self, :data, asset_origin],
        img_src: [:self, :data, :blob, asset_origin, storage_origin, *branding_origins, *tag_manager, *analytics],
        media_src: [:self, :data, :blob, storage_origin],
        connect_src: [:self, storage_origin, COUNTRY_LOOKUP, FONT_AWESOME_ICONS, *tag_manager, *analytics],
        frame_src: [:self, *tag_manager],
        frame_ancestors: [:self],
        base_uri: [:self],
        object_src: [:none]
      }
    end

    def storage_origin = self.class.storage_origin

    def asset_origin
      host = Rails.application.config.asset_host
      return unless host.is_a?(String)

      self.class.origin(host.include?("//") ? host : "https://#{host}")
    end

    def branding_origins
      settings = Rails.configuration.x.project_settings
      [settings.logo_url, settings.favicon_url, Catalyst::PlatformSettings.fetch("login-image", nil)].map { |url| self.class.origin(url) }
    end

    def tag_manager = Catalyst.config.gtm_enabled? ? [GOOGLE_TAG_MANAGER] : []

    def analytics = Catalyst.config.gtm_enabled? ? GOOGLE_ANALYTICS : []
  end
end

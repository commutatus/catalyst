module Catalyst
  # Chat content can repeat text an attacker stored in a record, so it must not load or hide a link to another site.
  class BotContentFilter
    MEDIA_SELECTOR = "img, picture, source, video, audio, track, iframe, embed, object".freeze
    URL_LOADING_ATTRIBUTES = %w[srcset poster style].freeze
    # Browsers read "//host", "/\host" and "/<tab>/host" as another site.
    LOCAL_PATH = %r{\A/(?![/\\])[^\\[:space:][:cntrl:]]*\z}
    LINK_REL = "noopener noreferrer nofollow".freeze

    def self.call(html)
      new(html).call
    end

    def initialize(html)
      @fragment = Nokogiri::HTML.fragment(html.to_s)
    end

    def call
      fragment.css(MEDIA_SELECTOR).each { |node| node.remove unless trusted_url?(node["src"]) }
      fragment.css("*").each { |node| URL_LOADING_ATTRIBUTES.each { |name| node.remove_attribute(name) } }
      fragment.css("a[href]").each { |link| trusted_url?(link["href"]) ? open_in_new_tab(link) : show_as_text(link) }
      fragment.to_html
    end

    private

    attr_reader :fragment

    def open_in_new_tab(link)
      link["target"] = "_blank"
      link["rel"] = LINK_REL
    end

    def show_as_text(link)
      url = link["href"].delete_prefix("mailto:")
      link.add_child(Nokogiri::XML::Text.new(" (#{url})", link.document)) unless link.text.strip == url
      link.replace(link.children)
    end

    def trusted_url?(url)
      return false if url.blank?
      return true if url.match?(LOCAL_PATH)
      return false if url.match?(/[\\[:space:][:cntrl:]]/)

      uri = URI.parse(url)
      uri.is_a?(URI::HTTP) && uri.userinfo.nil? && trusted_hosts.include?(uri.host.to_s.downcase)
    rescue URI::InvalidURIError
      false
    end

    def trusted_hosts
      @trusted_hosts ||= [
        host_of(Rails.application.credentials[:be_url]),
        host_of(Rails.application.routes.default_url_options[:host]),
        host_of(Rails.application.config.action_mailer.default_url_options&.dig(:host)),
        *Catalyst.config.catalyst_ai_trusted_link_hosts.map(&:downcase)
      ].compact.to_set
    end

    def host_of(url)
      return if url.blank?

      URI.parse(url.include?("://") ? url : "https://#{url}").host&.downcase
    rescue URI::InvalidURIError
      nil
    end
  end
end

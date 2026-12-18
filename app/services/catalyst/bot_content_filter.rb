module Catalyst
  # Chat content can repeat text an attacker stored in a record, so it must not load anything from another site
  # or hide where a link goes.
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
      fragment.css("a[href]").each { |link| filter_link(link) }
      fragment.to_html
    end

    private

    attr_reader :fragment

    def filter_link(link)
      url = link["href"]
      return open_in_new_tab(link) if trusted_url?(url)

      host = outside_host(url)
      return show_as_text(link) unless host

      open_in_new_tab(link)
      show_host(link, host)
    end

    def open_in_new_tab(link)
      link["target"] = "_blank"
      link["rel"] = LINK_REL
    end

    def show_as_text(link)
      url = link["href"].delete_prefix("mailto:")
      link.add_child(Nokogiri::XML::Text.new(" (#{url})", link.document)) unless link.text.strip == url
      link.replace(link.children)
    end

    # Clicking the link is up to the user, so it stays a link, but its text must say where it goes.
    def show_host(link, host)
      text = link.text.strip
      return if text == link["href"] || text.end_with?("(#{host})")

      link.add_child(Nokogiri::XML::Text.new(" (#{host})", link.document))
    end

    # The host of an http(s) URL that browsers and URI read the same way, or nil.
    def outside_host(url)
      return if url.blank? || url.match?(/[\\[:space:][:cntrl:]]/)

      uri = URI.parse(url)
      uri.host.downcase if uri.is_a?(URI::HTTP) && uri.userinfo.nil? && uri.host.present?
    rescue URI::InvalidURIError
      nil
    end

    def trusted_url?(url)
      return false if url.blank?

      url.match?(LOCAL_PATH) || trusted_hosts.include?(outside_host(url))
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

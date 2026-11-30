module Catalyst
  module OmniChannel
    # Strips quoted reply history (previous messages, signatures) from inbound
    # email bodies so threads render only the fresh reply text.
    class ReplyExtractor
      Result = Struct.new(:text, :html, keyword_init: true)

      HTML_QUOTE_MARKERS = [
        '<div class="gmail_quote',
        '<div class="gmail_attr',
        "<blockquote"
      ].freeze

      TEXT_QUOTE_PATTERNS = [
        /(^|\n)\s*on .{0,300}? wrote:/im,
        /(^|\n)-{2,}\s*original message\s*-{2,}/i,
        /(^|\n)-{2,}\s*forwarded message\s*-{2,}/i
      ].freeze

      class << self
        def extract(body_text, body_html)
          Result.new(text: strip_text(body_text), html: strip_html(body_html))
        end

        private

        def strip_text(body_text)
          return body_text if body_text.blank?

          cut = TEXT_QUOTE_PATTERNS.filter_map { |pattern| body_text.index(pattern) }.min
          return body_text if cut.nil?

          stripped = body_text[0, cut].strip
          stripped.presence || body_text
        end

        def strip_html(body_html)
          return body_html if body_html.blank?

          lowered = body_html.downcase
          cut = HTML_QUOTE_MARKERS.filter_map { |marker| lowered.index(marker) }.min
          return body_html if cut.nil?

          stripped = body_html[0, cut].strip
          stripped.presence || body_html
        end
      end
    end
  end
end

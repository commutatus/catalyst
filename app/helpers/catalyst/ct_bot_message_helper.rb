module Catalyst
  module CtBotMessageHelper
    CT_BOT_MESSAGE_TAGS = %w[
      p br strong b em i u del ul ol li code pre a img blockquote hr h1 h2 h3 h4 h5 h6 table thead tbody tr th td
    ].freeze
    CT_BOT_MESSAGE_ATTRIBUTES = %w[target rel].freeze

    # The one place a message becomes HTML, so the chat widget and the admin pages can't drift apart.
    # The filter removes outside media and labels outside links; sanitize then drops any other markup.
    def ct_bot_message_html(message)
      html = Catalyst::BotContentFilter.call(message.content.to_s)
      sanitize(html, tags: CT_BOT_MESSAGE_TAGS,
        attributes: ActionView::Base.sanitized_allowed_attributes + CT_BOT_MESSAGE_ATTRIBUTES)
    end

    def ct_bot_message_content(message, _field_name = nil)
      content_tag(:div, ct_bot_message_html(message), class: "lexxy-content")
    end
  end
end

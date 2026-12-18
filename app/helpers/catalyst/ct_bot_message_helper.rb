module Catalyst
  module CtBotMessageHelper
    def ct_bot_message_content(message, _field_name = nil)
      html = Catalyst::BotContentFilter.call(message.content.to_s)
      content_tag(:div, html.html_safe, class: "lexxy-content")
    end
  end
end

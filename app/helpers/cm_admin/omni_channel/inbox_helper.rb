module CmAdmin
  module OmniChannel
    module InboxHelper
      def relative_date(date)
        return "" if date.blank?
        return "Today" if date.to_date == Date.current
        return "Yesterday" if date.to_date == Date.current - 1.day

        date.strftime("%d/%m/%y")
      end

      def message_preview(message)
        text = message.body_text.presence || message.subject.presence || "(attachment)"
        text.to_s.gsub(/\s+/, " ").truncate(48)
      end

      def renderable_body(message)
        message.body_html.presence || ERB::Util.html_escape(message.body_text.to_s).gsub("\n", "<br>")
      end

      def attachment_chips(message)
        chips = message.cm_message_attachments.reject(&:inline?).select(&:downloaded?).map do |attachment|
          link_to Rails.application.routes.url_helpers.rails_blob_path(attachment.attachment, disposition: "attachment"),
            class: "cm-omni-inbox__attachment" do
            safe_join [content_tag(:i, "", class: "fa-solid fa-paperclip"), content_tag(:span, attachment.filename)]
          end
        end
        safe_join chips
      end

      def channel_tabs(conversation)
        CmAdmin.config.omni_channel.channels.map do |channel|
          sibling = if channel.to_s == conversation.channel
            conversation
          elsif conversation.contact.present?
            CmConversation.linked_to(conversation.contact).where(channel: channel).recent.first
          else
            CmConversation.for_identifier(channel, conversation.identifier).recent.first
          end
          {channel: channel.to_s, conversation: sibling, unread: sibling&.unread_count.to_i}
        end
      end

      def sender_identities_for(channel)
        CmAdmin.config.omni_channel.sender_identities_for(channel)
          .map { |identity| ["#{identity[:label]}: #{identity[:identifier]}", identity[:identifier]] }
      end
    end
  end
end

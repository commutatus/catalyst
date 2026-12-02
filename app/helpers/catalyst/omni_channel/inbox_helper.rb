module Catalyst
  module OmniChannel
    module InboxHelper
      CHANNEL_LABELS = {"sms" => "SMS"}.freeze

      def channel_label(channel)
        CHANNEL_LABELS.fetch(channel.to_s) { channel.to_s.titleize }
      end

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
        chips = message.ct_message_attachments.reject(&:inline?).select(&:downloaded?).map do |attachment|
          link_to Rails.application.routes.url_helpers.rails_blob_path(attachment.attachment, disposition: "attachment"),
            class: "cm-omni-inbox__attachment" do
            safe_join [content_tag(:i, "", class: "fa-solid fa-paperclip"), content_tag(:span, attachment.filename)]
          end
        end
        safe_join chips
      end

      def sender_display_name(senders, message)
        participant = senders[message.from_identifier]
        ContactLinker.display_name_for(participant&.contact, message.from_identifier)
      end

      def channel_tabs(conversation)
        channels = Catalyst.config.omni_channel.channels.map(&:to_s)
        other_channels = channels - [conversation.channel.to_s]
        siblings = if conversation.contact.present?
          Catalyst::Conversation.linked_to(conversation.contact).where(channel: other_channels).recent.index_by(&:channel)
        else
          Catalyst::Conversation.for_identifier(other_channels, conversation.identifier)
            .where(sender_identifier: conversation.sender_identifier).recent.index_by(&:channel)
        end
        unread = Catalyst::OmniChannel::ConversationList.unread_counts_for(::Current.user,
          siblings.values.compact.map(&:id) + [conversation.id])
        channels.map do |channel|
          sibling = (channel == conversation.channel) ? conversation : siblings[channel]
          {channel: channel, conversation: sibling, unread: unread[sibling&.id].to_i}
        end
      end

      def sender_identities_for(channel)
        Catalyst.config.omni_channel.sender_identities_for(channel)
          .map { |identity| ["#{identity[:label]}: #{identity[:identifier]}", identity[:identifier]] }
      end
    end
  end
end

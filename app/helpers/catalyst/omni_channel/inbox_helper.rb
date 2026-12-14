module Catalyst
  module OmniChannel
    module InboxHelper
      CHANNEL_LABELS = {"sms" => "SMS", "whatsapp" => "WhatsApp"}.freeze
      CHANNEL_ICONS = {"email" => "fa-regular fa-envelope", "sms" => "fa-regular fa-message",
                       "whatsapp" => "fa-brands fa-whatsapp"}.freeze

      def channel_label(channel)
        CHANNEL_LABELS.fetch(channel.to_s) { channel.to_s.titleize }
      end

      def channel_icon(channel, **options)
        content_tag(:i, "", class: class_names(CHANNEL_ICONS[channel.to_s], options[:class]), "aria-hidden": true)
      end

      def thread_title(conversation)
        return conversation.display_name if conversation.is_group? || !conversation.sms?

        name = conversation.display_name
        (name == conversation.identifier) ? name : "#{name} (#{conversation.identifier})"
      end

      def list_preview_sender(conversation, message)
        return "You" if message.outbound?
        return unless conversation.is_group?

        participant = conversation.ct_conversation_participants.find { |member| member.identifier == message.from_identifier }
        ContactLinker.display_name_for(participant&.contact, message.from_identifier).to_s.split(" ").first
      end

      def member_label(participant)
        ContactLinker.display_name_for(participant.contact, participant.identifier)
      end

      def message_blocks(messages)
        messages.chunk_while do |previous, current|
          !previous.system_event? && !current.system_event? && !previous.failed? &&
            previous.direction == current.direction && previous.from_identifier == current.from_identifier &&
            current.created_at - previous.created_at < 5.minutes
        end
      end

      def message_status_label(message)
        message.outbound? ? message.status.titleize : nil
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
            class: "chip" do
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

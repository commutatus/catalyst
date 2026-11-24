require "digest"

module CmAdmin
  module OmniChannel
    class MessageSender
      Result = Struct.new(:success?, :conversation, :message, :error, keyword_init: true)

      def initialize(user:, conversation: nil, attributes: {})
        @user = user
        @conversation = conversation
        @attributes = attributes.to_h.with_indifferent_access
      end

      def call
        channel = (@conversation&.channel || @attributes[:channel]).to_s
        return invalid("Channel is required") if channel.blank?
        return invalid("Channel is not enabled") unless enabled_channel?(channel)
        return invalid("Invalid from address") unless identity_allowed?(channel)

        message = nil
        ActiveRecord::Base.transaction do
          @conversation ||= create_conversation(channel)
          message = create_message(channel)
          @conversation.register_outbound_message!
        end
        CmAdmin::OmniChannel::SendMessageJob.perform_later(message.id)
        CtMessageDraft.find_by(user: @user, channel: channel, conversation: @conversation)&.destroy
        Broadcasts.thread_updated(@conversation, channel)
        Broadcasts.list_updated
        Result.new(success?: true, conversation: @conversation, message: message)
      rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique => e
        invalid(e.message)
      end

      private

      def create_conversation(channel)
        recipients = recipients_for(channel)
        if channel.to_s == "sms" && recipients.many?
          find_or_create_group_conversation(recipients)
        else
          find_or_create_direct_conversation(channel, recipients)
        end
      end

      def find_or_create_direct_conversation(channel, recipients)
        ActiveRecord::Base.transaction do
          lock_direct_conversation_key(channel, recipients)
          conversation = CtConversation.find_or_create_by!(channel: channel.to_sym,
            sender_identifier: @attributes[:from_identifier], identifier: recipients.first) do |new_conversation|
            new_conversation.subject = @attributes[:subject]
            new_conversation.contact = ContactLinker.link_for(channel, recipients.first)
          end
          add_participants(conversation, recipients)
          conversation
        end
      end

      # Email has no unique index on (channel, sender, identifier) — a contact
      # may have multiple email threads — so concurrent outbound sends could
      # each create a thread. The advisory lock serializes them; it is held
      # until the surrounding transaction commits.
      def lock_direct_conversation_key(channel, recipients)
        key = "#{channel}:#{@attributes[:from_identifier]}:#{recipients.first}"
        lock_id = Digest::MD5.hexdigest(key)[0, 15].to_i(16)
        ActiveRecord::Base.connection.execute("SELECT pg_advisory_xact_lock(#{lock_id})")
      end

      def find_or_create_group_conversation(recipients)
        group_key = CtConversation.group_key_for(:sms, @attributes[:from_identifier], recipients)
        conversation = CtConversation.find_or_create_by!(channel: :sms, group_key: group_key) do |new_conversation|
          new_conversation.identifier = group_key
          new_conversation.sender_identifier = @attributes[:from_identifier]
          new_conversation.is_group = true
          new_conversation.subject = @attributes[:subject]
        end
        add_participants(conversation, recipients)
        conversation
      end

      def add_participants(conversation, recipients)
        recipients.each do |identifier|
          conversation.ct_conversation_participants.create_or_find_by!(identifier: identifier)
        end
      end

      def recipients_for(channel)
        @recipients ||= {}
        @recipients[channel] ||= begin
          identifiers = CmAdmin::Utils.normalize_identifiers(@attributes[:to])
          (channel.to_s == "sms") ? CmAdmin::Utils.normalize_phone(identifiers) : identifiers
        end
      end

      def create_message(channel)
        metadata = {cc: CmAdmin::Utils.normalize_identifiers(@attributes[:cc]).presence,
                    bcc: CmAdmin::Utils.normalize_identifiers(@attributes[:bcc]).presence}.compact
        message = @conversation.ct_messages.create!(
          direction: :outbound,
          channel: channel,
          provider: CmAdmin.config.omni_channel.provider_for(channel),
          status: :queued,
          subject: @attributes[:subject],
          body_text: @attributes[:body_text],
          body_html: sanitize_outbound_html(normalize_editor_attachments(@attributes[:body])),
          from_identifier: @attributes[:from_identifier],
          to_identifiers: recipients_for(channel),
          sent_by: @user,
          metadata: metadata
        )
        attach_files(message)
        message
      end

      def attach_files(message)
        attachment_sources.each do |source|
          attachment = message.ct_message_attachments.create!(
            media_type: CtMessageAttachment.media_type_for(source[:content_type]),
            disposition: :attachment,
            filename: source[:filename],
            content_type: source[:content_type],
            byte_size: source[:byte_size]
          )
          attachment.attachment.attach(source[:attachable])
        end
      end

      def attachment_sources
        uploaded_files = Array(@attributes[:attachments]).filter_map do |uploaded|
          next unless uploaded.respond_to?(:original_filename)

          {attachable: uploaded, filename: uploaded.original_filename,
           content_type: uploaded.content_type, byte_size: uploaded.tempfile.size}
        end
        stored_blobs = Array(@attributes[:attachment_signed_ids]).filter_map do |signed_id|
          blob = begin
            ActiveStorage::Blob.find_signed(signed_id)
          rescue
            next
          end
          {attachable: blob, filename: blob.filename.to_s,
           content_type: blob.content_type, byte_size: blob.byte_size}
        end
        uploaded_files + stored_blobs
      end

      def identity_allowed?(channel)
        identifier = @attributes[:from_identifier].presence
        return false if identifier.blank?

        CmAdmin.config.omni_channel.identity_allowed?(channel.to_sym, identifier)
      end

      def enabled_channel?(channel)
        CmAdmin.config.omni_channel.channels.map(&:to_sym).include?(channel.to_sym)
      end

      def sanitize_outbound_html(html)
        return if html.blank?

        Rails::HTML4::Sanitizer.safe_list_sanitizer.new.sanitize(html, attributes: %w[style href src alt])
      end

      def normalize_editor_attachments(html)
        html.to_s.gsub(%r{<action-text-attachment[^>]*(?:/>|>.*?</action-text-attachment>)}m) do |tag|
          blob = blob_from_attachment_tag(tag)
          next "" if blob.blank?

          %(<img src="#{CmAdmin::Utils.inline_blob_path(blob)}" alt="#{ERB::Util.html_escape(blob.filename.to_s)}">)
        end
      end

      def blob_from_attachment_tag(tag)
        sgid = tag[/sgid="([^"]+)"/, 1]
        return if sgid.blank?

        ActionText::Attachable.from_attachable_sgid(sgid)
      rescue
        nil
      end

      def invalid(error)
        Result.new(success?: false, error: error)
      end
    end
  end
end

module Catalyst
  module OmniChannel
    class ConversationList
      LIST_LIMIT = 50

      class << self
        def rows(channel: nil, q: nil, user: nil)
          scope = Catalyst::Conversation.recent
          scope = scope.where(channel: channel) if channel.present?
          scope = scope.search_across(q) if q.present?
          conversations = scope.limit(LIST_LIMIT).includes(:ct_conversation_participants, :contact).to_a
          latest = Catalyst::Conversation.latest_messages_by_conversation(conversations)
          unread = unread_counts_for(user, conversations.map(&:id))
          group(conversations, latest, unread)
        end

        def unread_counts_for(user, conversation_ids)
          return {} if user.blank? || conversation_ids.empty?

          reads = Catalyst::ConversationRead.where(user_id: user.id, conversation_id: conversation_ids)
            .index_by(&:conversation_id)
          counts = Hash.new(0)
          Catalyst::Message.where(conversation_id: conversation_ids, direction: :inbound)
            .pluck(:conversation_id, :created_at).each do |conversation_id, created_at|
            read = reads[conversation_id]
            counts[conversation_id] += 1 if read.blank? || created_at > read.last_read_at
          end
          counts
        end

        def total_unread_count_for(user)
          return 0 if user.blank?

          Rails.cache.fetch("ct_omni_nav_unread/#{user.id}", expires_in: 30.seconds) do
            Catalyst::Message.where(direction: :inbound)
              .where("created_at > COALESCE((SELECT last_read_at FROM ct_conversation_reads
                WHERE ct_conversation_reads.conversation_id = ct_messages.conversation_id AND user_id = :user_id),
                '1970-01-01'::timestamp)", user_id: user.id).count
          end
        end

        def group(conversations, latest_messages, unread_counts = {})
          conversations.group_by { |conversation| conversation.contact_id ? "#{conversation.contact_type}##{conversation.contact_id}" : conversation.identifier }
            .map do |key, threads|
            latest_thread = threads.max_by { |thread| thread.last_message_at || thread.created_at }
            {
              key: key,
              conversation: latest_thread,
              channels: threads.map(&:channel).uniq,
              unread_count: threads.sum { |thread| unread_counts[thread.id].to_i },
              latest_message: latest_messages[latest_thread.id]
            }
          end.sort_by { |row| row[:conversation].last_message_at || row[:conversation].created_at }.reverse
        end
      end
    end
  end
end

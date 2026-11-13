module CmAdmin
  module OmniChannel
    class ConversationList
      LIST_LIMIT = 50

      class << self
        def rows(channel: nil, q: nil)
          scope = CmConversation.recent
          scope = scope.where(channel: channel) if channel.present?
          scope = scope.search_across(q) if q.present?
          conversations = scope.limit(LIST_LIMIT).to_a
          latest = CmConversation.latest_messages_by_conversation(conversations)
          group(conversations, latest)
        end

        def group(conversations, latest_messages)
          conversations.group_by { |conversation| conversation.contact_id ? "#{conversation.contact_type}##{conversation.contact_id}" : conversation.identifier }
            .map do |key, threads|
            latest_thread = threads.max_by { |thread| thread.last_message_at || thread.created_at }
            {
              key: key,
              conversation: latest_thread,
              channels: threads.map(&:channel).uniq,
              unread_count: threads.sum(&:unread_count),
              latest_message: latest_messages[latest_thread.id]
            }
          end.sort_by { |row| row[:conversation].last_message_at || row[:conversation].created_at }.reverse
        end
      end
    end
  end
end

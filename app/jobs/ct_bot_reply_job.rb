class CtBotReplyJob < ApplicationJob
  queue_as { PLATFORM_SETTINGS['ct-bot-queue'].presence || 'default' }

  ERROR_MESSAGE = 'Sorry, something went wrong. Please try again. ' \
                  'If the problem persists, contact the developer.'.freeze
  BROADCAST_INTERVAL = 0.25
  WAIT_PERIOD = 2.seconds
  TOKEN_TTL = 1.day

  def self.schedule(reply)
    token = SecureRandom.uuid
    Sidekiq.redis do |redis|
      redis.set(redis_key(reply.ct_bot_conversation_id), token, ex: TOKEN_TTL.to_i)
    end
    set(wait: WAIT_PERIOD).perform_later(reply.id, token)
  end

  def self.redis_key(conversation_id)
    "ct_bot_reply:conversation:#{conversation_id}"
  end

  def perform(reply_id, token)
    reply = CtBotMessage.find_by(id: reply_id)
    return unless reply

    stored_token = Sidekiq.redis { |redis| redis.get(self.class.redis_key(reply.ct_bot_conversation_id)) }
    return reply.destroy if stored_token != token

    conversation = reply.ct_bot_conversation
    Current.user = conversation.user

    *history, last = conversation.ct_bot_messages.with_rich_text_content.with_attached_files
                                 .where.not(role: :assistant, status: :pending)
                                 .order(:created_at)
    agent = CtBotAgent.new
    request_payloads = []
    agent.before_request { |payload| request_payloads << payload }
    history.each do |message|
      agent.add_message(role: message.role.to_sym, content: message.content.to_plain_text.presence,
                        attachments: message.files.map(&:blob))
    end

    response = stream_reply(agent, last, reply)
    questions = pending_questions(agent)
    unless questions.any? || (response.stopped? && response.content.present?)
      raise "Unexpected finish_reason: #{response.finish_reason.inspect}"
    end

    save_reply(reply, response.content, questions)
  rescue StandardError => e
    Airbrake.notify(e)
    Rails.logger.error("CtBotReplyJob failed: #{e.class} - #{e.message}")
    reply&.update!(content: ERROR_MESSAGE, status: :failed, read: false)
  ensure
    track_cost(reply, agent, request_payloads)
    if reply&.persisted?
      CmAdmin::CtBotUnreadChannel.broadcast_count(reply.ct_bot_conversation.user_id)
      reply.broadcast
    end
  end

  private

  def stream_reply(agent, message, reply)
    broadcasted_at = 0
    content = ''
    agent.ask(message.content.to_plain_text.presence, with: message.files.map(&:blob)) do |chunk|
      next if chunk.content.blank?

      reply.content = markdown_to_html(content << chunk.content)
      next if Process.clock_gettime(Process::CLOCK_MONOTONIC) - broadcasted_at < BROADCAST_INTERVAL

      reply.broadcast
      broadcasted_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end

  def pending_questions(agent)
    agent.pending_approvals.select { |call| call.name == AskUserQuestionTool.tool_name }
  end

  def save_reply(reply, text, questions)
    reply.transaction do
      questions.each do |call|
        reply.ct_bot_artifacts.create!(kind: :question, payload: call.arguments.deep_stringify_keys,
                                       tool_call_id: call.id)
      end
      content = [text, *reply.ct_bot_artifacts.map { |artifact| artifact.payload['question'] }]
                .compact_blank.join("\n\n")
      reply.update!(content: markdown_to_html(content), status: :success, read: false)
    end
  end

  def track_cost(message, agent, request_payloads)
    return if message.nil? || !message.persisted? || agent.nil?

    entries = agent.chat.usage_entries
    return if entries.empty?

    message.transaction do
      entries.each_with_index do |entry, index|
        tokens = entry.tokens
        tracking = message.cost_trackings.create!(
          provider: entry.provider,
          model: entry.model,
          input_tokens: tokens.input || 0,
          output_tokens: tokens.output || 0,
          cache_read_tokens: tokens.cache_read || 0,
          thinking_tokens: tokens.thinking || 0,
          total_cost_cents: (entry.cost.total || 0) * 100,
          details: entry_details(entry)
        )
        payload = request_payloads[index] || request_payloads.last
        next if payload.blank?

        tracking.request_payload.attach(
          io: StringIO.new(payload.to_json),
          filename: "request_payload-#{tracking.id}.json",
          content_type: 'application/json'
        )
      end
    end
  rescue StandardError => e
    Rails.logger.error("CtBotReplyJob cost tracking failed: #{e.class} - #{e.message}")
  end

  def entry_details(entry)
    response = entry.message
    tool_calls = response&.tool_calls
    tool_calls = tool_calls.values if tool_calls.is_a?(Hash)

    {
      operation: entry.operation,
      finish_reason: response&.finish_reason,
      tool_calls: Array(tool_calls).map { |call| { name: call.name, arguments: call.arguments } },
      server_tool_use: entry.tokens.server_tool_use
    }.compact
  end

  def markdown_to_html(markdown)
    Commonmarker.to_html(markdown, plugins: { syntax_highlighter: nil })
  end
end

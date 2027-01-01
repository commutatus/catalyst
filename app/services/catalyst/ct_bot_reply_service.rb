module Catalyst
  class CtBotReplyService
    ERROR_MESSAGE = "Sorry, something went wrong. Please try again. " \
                    "If the problem persists, contact the developer.".freeze
    BROADCAST_INTERVAL = 0.25
    TOOL_LIMIT_MESSAGE = "This needed too many steps, so I stopped. " \
                         "Send a message to continue, or ask a narrower question.".freeze
    REPLY_LIMIT_MESSAGE = "This reply got too long, so I stopped. " \
                          "Send a message to continue, or ask a narrower question.".freeze
    CONFIRMATION_PROMPT = "Please review the details below and confirm before I proceed.".freeze

    attr_reader :conversation

    def self.call(conversation)
      new(conversation).call
    end

    def initialize(conversation)
      @conversation = conversation
      @request_payloads = []
    end

    def call
      ::Current.user = conversation.user
      reply_to_conversation unless conversation.running?
    end

    private

    def reply_to_conversation
      @last_message_id = conversation.ct_bot_messages.maximum(:id)
      limit_message = Catalyst::BotUsageLimits.new(conversation.user, conversation).reply_error
      return save_notice(limit_message) if limit_message

      response = stream_reply
      return save_notice(REPLY_LIMIT_MESSAGE) if response.max_tokens? && chat.pending_questions.empty?
      if chat.pending_questions.empty? && (!response.stopped? || response.content.blank?)
        raise "Unexpected finish_reason: #{response.finish_reason.inspect}"
      end

      save_reply(response.content.to_s)
    rescue RubyLLM::ToolRoundLimitError
      save_notice(TOOL_LIMIT_MESSAGE)
    rescue => e
      Catalyst.report_error(e)
      Rails.logger.error("Catalyst::CtBotReplyService failed: #{e.class} - #{e.message}")
      @reply = reply || conversation.ct_bot_messages.new(role: :assistant)
      reply.update!(content: ERROR_MESSAGE, status: :failed, read: false)
    ensure
      if reply&.persisted?
        attach_request_payloads
        Catalyst::CtBotUnreadChannel.broadcast_count(conversation.user_id)
        reply.broadcast
      end
    end

    def chat
      @chat ||= Catalyst::BotAgent.find(conversation.id).tap do |chat|
        chat.with_max_output_tokens(Catalyst::BotUsageLimits[:reply_tokens])
        chat.before_request { |payload| @request_payloads << payload } if save_request_payloads?
      end
    end

    def save_request_payloads? = Catalyst.config.catalyst_ai_save_request_payloads

    def save_notice(text)
      @reply = reply || conversation.ct_bot_messages.new(role: :assistant)
      reply.update!(content: text, status: :success, read: false)
    end

    def reply
      @reply ||= conversation.ct_bot_messages.assistant.where("id > ?", @last_message_id).last
    end

    def stream_reply
      chat.pending_questions.each { |question| chat.decline(question.id) }

      content = +""
      broadcasted_at = 0
      chat.complete do |chunk|
        next if chunk.content.blank?

        content << chunk.content
        next if Process.clock_gettime(Process::CLOCK_MONOTONIC) - broadcasted_at < BROADCAST_INTERVAL

        chunk.message.content = markdown_to_html(content)
        chunk.message.broadcast
        broadcasted_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
    end

    def save_reply(text)
      calls = chat.pending_questions.select(&:approval?).map(&:tool_call)
      question_calls, write_calls = calls.partition { |call| call.name == AskUserQuestionTool.tool_name }

      reply.transaction do
        questions = question_calls.flat_map do |call|
          reply.ct_bot_artifacts.create!(kind: :question, payload: call.arguments.deep_stringify_keys,
            tool_call_id: call.id).questions
        end
        if write_calls.any?
          reply.ct_bot_artifacts.create!(kind: :confirmation,
            payload: {"tool_calls" => write_calls.map { |call| call.to_h.deep_stringify_keys }})
        end
        content = [text, *questions.pluck("question"), (CONFIRMATION_PROMPT if write_calls.any?)]
        reply.update!(content: markdown_to_html(content.compact_blank.join("\n\n")), status: :success, read: false)
      end
    end

    def attach_request_payloads
      return unless save_request_payloads?

      reply.ruby_llm_usages.each_with_index do |entry, index|
        payload = @request_payloads[index] || @request_payloads.last
        next if payload.blank?

        entry.request_payload.attach(
          io: StringIO.new(Catalyst::BotRequestPayloadRedactor.call(payload).to_json),
          filename: "request_payload-#{entry.id}.json",
          content_type: "application/json"
        )
      end
    rescue => e
      Rails.logger.error("Catalyst::CtBotReplyService request payload attach failed: #{e.class} - #{e.message}")
    end

    def markdown_to_html(markdown)
      html = Commonmarker.to_html(markdown, plugins: {syntax_highlighter: nil})
      Catalyst::BotContentFilter.call(html)
    end
  end
end

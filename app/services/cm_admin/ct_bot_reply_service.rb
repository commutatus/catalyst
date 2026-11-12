module CmAdmin
  class CtBotReplyService
    ERROR_MESSAGE = "Sorry, something went wrong. Please try again. " \
                    "If the problem persists, contact the developer.".freeze
    BROADCAST_INTERVAL = 0.25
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
      Current.user = conversation.user
      reply_to_conversation unless conversation.running?
    end

    private

    def reply_to_conversation
      @last_message_id = conversation.ct_bot_messages.maximum(:id)
      response = stream_reply
      if chat.pending_questions.empty? && (!response.stopped? || response.content.blank?)
        raise "Unexpected finish_reason: #{response.finish_reason.inspect}"
      end

      save_reply(response.content.to_s)
    rescue => e
      CmAdmin.report_error(e)
      Rails.logger.error("CmAdmin::CtBotReplyService failed: #{e.class} - #{e.message}")
      @reply = reply || conversation.ct_bot_messages.new(role: :assistant)
      reply.update!(content: ERROR_MESSAGE, status: :failed, read: false)
    ensure
      if reply&.persisted?
        track_cost
        CmAdmin::CtBotUnreadChannel.broadcast_count(conversation.user_id)
        reply.broadcast
      end
    end

    def chat
      @chat ||= CtBotAgent.find(conversation.id).before_request { |payload| @request_payloads << payload }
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

        chunk.message.content = markdown_to_html(content << chunk.content)
        next if Process.clock_gettime(Process::CLOCK_MONOTONIC) - broadcasted_at < BROADCAST_INTERVAL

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

    def track_cost
      reply.transaction do
        reply.ruby_llm_usages.each_with_index do |entry, index|
          tokens = entry.tokens
          tracking = reply.cost_trackings.create!(
            provider: entry.provider,
            model: entry.model,
            input_tokens: tokens.input || 0,
            output_tokens: tokens.output || 0,
            cache_read_tokens: tokens.cache_read || 0,
            thinking_tokens: tokens.thinking || 0,
            total_cost_cents: (entry.cost.total || 0) * 100,
            details: entry_details(entry)
          )
          payload = @request_payloads[index] || @request_payloads.last
          next if payload.blank?

          tracking.request_payload.attach(
            io: StringIO.new(payload.to_json),
            filename: "request_payload-#{tracking.id}.json",
            content_type: "application/json"
          )
        end
      end
    rescue => e
      Rails.logger.error("CmAdmin::CtBotReplyService cost tracking failed: #{e.class} - #{e.message}")
    end

    def entry_details(entry)
      response = entry.message

      {
        operation: entry.operation,
        finish_reason: response&.finish_reason,
        tool_calls: response&.tool_calls&.map { |call| {name: call.name, arguments: call.arguments} }&.presence,
        server_tool_use: entry.tokens.server_tool_use
      }.compact
    end

    def markdown_to_html(markdown)
      html = Commonmarker.to_html(markdown, plugins: {syntax_highlighter: nil})
      fragment = Nokogiri::HTML.fragment(html)
      fragment.css("a[href]").each do |link|
        link["target"] = "_blank"
      end
      fragment.to_html
    end
  end
end

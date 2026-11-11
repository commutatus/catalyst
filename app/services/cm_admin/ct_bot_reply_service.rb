module CmAdmin
  class CtBotReplyService
    ERROR_MESSAGE = "Sorry, something went wrong. Please try again. " \
                    "If the problem persists, contact the developer.".freeze
    BROADCAST_INTERVAL = 0.25
    CONFIRMATION_PROMPT = "Please review the details below and confirm before I proceed.".freeze

    attr_reader :reply

    def self.call(reply)
      new(reply).call
    end

    def initialize(reply)
      @reply = reply
    end

    def call
      Current.user = conversation.user

      response = stream_reply
      if agent.pending_questions.empty? && (!response.stopped? || response.content.blank?)
        raise "Unexpected finish_reason: #{response.finish_reason.inspect}"
      end

      save_reply(response.content)
    rescue => e
      CmAdmin.report_error(e)
      Rails.logger.error("CmAdmin::CtBotReplyService failed: #{e.class} - #{e.message}")
      reply.update!(content: ERROR_MESSAGE, status: :failed, read: false)
    ensure
      track_cost
      if reply.persisted?
        CmAdmin::CtBotUnreadChannel.broadcast_count(conversation.user_id)
        reply.broadcast
      end
    end

    private

    def conversation
      @conversation ||= reply.ct_bot_conversation
    end

    def messages
      @messages ||= conversation.ct_bot_messages.with_rich_text_content.with_attached_files
        .where.not(role: :assistant, status: :pending)
        .where(created_at: ..reply.created_at)
        .order(:created_at)
        .to_a
    end

    def history
      messages[0...-1]
    end

    def last_message
      messages.last
    end

    def request_payloads
      @request_payloads ||= []
    end

    def agent
      @agent ||= CtBotAgent.new.tap do |agent|
        agent.before_request { |payload| request_payloads << payload }
        history.each do |message|
          tool_calls = confirmation.tool_calls.index_by { |call| call["id"] } if message == confirmation&.ct_bot_message
          agent.add_message(role: message.role.to_sym, content: message.content.to_plain_text.presence,
            attachments: message.files.map(&:blob), tool_calls:)
        end
      end
    end

    def confirmation
      @confirmation ||= history.last&.ct_bot_artifacts&.find { |artifact| artifact.confirmation? && artifact.response.present? }
    end

    def pending_question_calls
      @pending_question_calls ||= pending_approval_calls.select { |call| call.name == AskUserQuestionTool.tool_name }
    end

    def pending_approval_calls
      agent.pending_questions.select(&:approval?).map(&:tool_call)
    end

    def stream_reply
      broadcasted_at = 0
      content = ""
      on_chunk = proc do |chunk|
        next if chunk.content.blank?

        reply.content = markdown_to_html(content << chunk.content)
        next if Process.clock_gettime(Process::CLOCK_MONOTONIC) - broadcasted_at < BROADCAST_INTERVAL

        reply.broadcast
        broadcasted_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
      return agent.ask(last_message.content.to_plain_text.presence, with: last_message.files.map(&:blob), &on_chunk) unless confirmation

      confirmation.tool_calls.each { |call| confirmation.approved? ? agent.approve(call["id"]) : agent.decline(call["id"]) }
      agent.complete(&on_chunk)
    end

    def save_reply(text)
      reply.transaction do
        questions = pending_question_calls.flat_map do |call|
          reply.ct_bot_artifacts.create!(kind: :question, payload: call.arguments.deep_stringify_keys,
            tool_call_id: call.id).questions
        end
        writes = pending_approval_calls - pending_question_calls
        if writes.any?
          reply.ct_bot_artifacts.create!(kind: :confirmation,
            payload: {"tool_calls" => writes.map { |call| call.to_h.deep_stringify_keys }})
        end
        content = [text, *questions.pluck("question")]
        content << CONFIRMATION_PROMPT if writes.any?
        content = content.compact_blank.join("\n\n")
        reply.update!(content: markdown_to_html(content), status: :success, read: false)
      end
    end

    def track_cost
      return if !reply.persisted? || @agent.nil?

      entries = agent.chat.usage_entries
      return if entries.empty?

      reply.transaction do
        entries.each_with_index do |entry, index|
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
          payload = request_payloads[index] || request_payloads.last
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

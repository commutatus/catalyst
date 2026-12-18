module Catalyst
  class CtBotReplyService
    ERROR_MESSAGE = "Sorry, something went wrong. Please try again. " \
                    "If the problem persists, contact the developer.".freeze
    BROADCAST_INTERVAL = 0.25
    TOOL_LIMIT_MESSAGE = "This needed too many steps, so I stopped. " \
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
      Time.use_zone(Catalyst::BotPresentation.zone) do
        reply_to_conversation unless conversation.running?
      end
    end

    private

    def reply_to_conversation
      @last_message_id = conversation.ct_bot_messages.maximum(:id)
      limit_message = Catalyst::BotUsageLimits.new(conversation.user, conversation).reply_error
      return save_notice(limit_message) if limit_message

      response = stream_reply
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

        chunk.message.content = markdown_to_html(content << chunk.content)
        next if Process.clock_gettime(Process::CLOCK_MONOTONIC) - broadcasted_at < BROADCAST_INTERVAL

        chunk.message.broadcast
        broadcasted_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end
    end

    def save_reply(text)
      calls = chat.pending_questions.select(&:approval?).map(&:tool_call)
      question_calls, write_calls = calls.partition { |call| call.name == AskUserQuestionTool.tool_name }
      text = presented_text(text) if question_calls.empty? && write_calls.empty?

      reply.transaction do
        question_calls.each do |call|
          reply.ct_bot_artifacts.create!(kind: :question, payload: call.arguments.deep_stringify_keys,
            tool_call_id: call.id).questions
        end
        if write_calls.any?
          reply.ct_bot_artifacts.create!(kind: :confirmation,
            payload: {"tool_calls" => write_calls.map do |call|
              call.to_h.deep_stringify_keys
            end})
        end
        content = [(text if question_calls.empty?), (CONFIRMATION_PROMPT if write_calls.any?)]
        reply.update!(content: markdown_to_html(content.compact_blank.join("\n\n")), status: :success, read: false)
      end
    end

    def presented_text(text)
      apply_nested_tables(apply_record_heading(text))
    rescue => e
      Rails.logger.error("Catalyst::CtBotReplyService reply presentation failed: #{e.class} - #{e.message}")
      text
    end

    def apply_record_heading(text)
      return text if text.blank? || detail_records.size != 1

      title, url = detail_records.first.values_at(:title, :url)
      return text if title.blank? || url.blank? || text.include?("](#{url})")

      heading = "### [#{title.gsub(/[\[\]]/, " ").squish}](#{url})"
      match = text.match(/\A\s*(?:#+\s*)?(?:\*\*|__)?#{Regexp.escape(title)}(?:\*\*|__)?(?=\s*(\n|$))/)
      return "#{heading}\n\n#{text}" unless match

      heading + match.post_match
    end

    def detail_records
      @detail_records ||= conversation.ct_bot_messages.assistant.where("id > ?", @last_message_id)
        .flat_map { |message| message.tool_calls.to_a }
        .select { |call| call.name.end_with?("_get") }
        .filter_map { |call| detail_record(call) }
        .uniq do |entry|
        [
          entry[:title], entry[:url]
        ]
      end
    end

    def detail_record(call)
      model = Catalyst::Mcp::Registry.mcp_models.sort_by { |item| -item.mcp_name.length }
        .find { |item| call.name.start_with?("#{item.mcp_name}_") }
      return unless model

      Catalyst::Authorization.load_permissions if Catalyst::Current.user_permissions.nil?
      scope = Catalyst::Authorization.policy_scope(model.name, :index, nil, missing: :none)
      record = Catalyst::Authorization.find_record(scope, call.arguments["id"].to_s)
      {
        model:, record:,
        title: Catalyst::Mcp::RecordSerializer.record_title(record, model),
        url: Catalyst.record_url_for(record)
      }
    rescue ActiveRecord::RecordNotFound
      nil
    end

    def apply_nested_tables(text)
      return text unless detail_records.one?

      detail_nested_tables.each_value do |table|
        next if text.include?(table[:header])

        lines = text.lines
        index = lines.index do |line|
          line.strip.sub(/\A[#*\s]+/, "").sub(/\*+\z/, "").strip.casecmp?(table[:title])
        end
        if index
          lines.insert(index + 1, "\n#{table[:markdown]}\n")
          text = lines.join
        else
          text = "#{text}\n\n**#{table[:title]}**\n\n#{table[:markdown]}"
        end
      end
      text
    end

    def detail_nested_tables
      @detail_nested_tables ||= detail_records.each_with_object({}) do |entry, acc|
        data = Catalyst::Mcp::RecordSerializer.show(entry[:record], entry[:model])
        result = Catalyst::BotPresentation.tool_result(JSON.parse(data.to_json), entry[:model])
        result.fetch("nested_tables", {}).each do |name, markdown|
          acc[name] = {title: name.to_s.humanize, markdown:, header: markdown.lines.first.to_s.strip}
        end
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

module Catalyst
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
      ::Current.user = conversation.user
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
      @chat ||= Catalyst::BotAgent.find(conversation.id).before_request { |payload| @request_payloads << payload }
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

    # A link to this app's record page reads as a chip inside the sentence. The reply can echo text from records,
    # so only same-origin record paths are chipped, and the chip links the path alone.
    def chip_record_link(link)
      uri = URI.parse(link["href"])
      return unless uri.path&.match?(record_path) && own_origin?(uri)

      link["href"] = uri.path
      link["class"] = "chat-widget__record-chip"
      link.prepend_child(%(<i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i>))
    rescue URI::InvalidURIError
      nil
    end

    def record_path
      %r{\A#{Regexp.escape(Catalyst::Engine.mount_path.to_s.chomp("/"))}/[a-z0-9_]+/\d+/?\z}
    end

    def own_origin?(uri)
      return uri.scheme.nil? if uri.host.nil?

      uri.scheme.in?(%w[http https]) && uri.host == URI.parse(Rails.application.credentials[:be_url].to_s).host
    end

    def attach_request_payloads
      reply.ruby_llm_usages.each_with_index do |entry, index|
        payload = @request_payloads[index] || @request_payloads.last
        next if payload.blank?

        entry.request_payload.attach(
          io: StringIO.new(payload.to_json),
          filename: "request_payload-#{entry.id}.json",
          content_type: "application/json"
        )
      end
    rescue => e
      Rails.logger.error("Catalyst::CtBotReplyService request payload attach failed: #{e.class} - #{e.message}")
    end

    def markdown_to_html(markdown)
      html = Commonmarker.to_html(markdown, plugins: {syntax_highlighter: nil})
      fragment = Nokogiri::HTML.fragment(html)
      fragment.css("a[href]").each do |link|
        link["target"] = "_blank"
        chip_record_link(link)
      end
      fragment.to_html
    end
  end
end

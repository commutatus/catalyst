# frozen_string_literal: true

module Catalyst
  class ScheduledQueryExecutionService
    def self.call(scheduled_query:)
      new(scheduled_query).call
    end

    def initialize(scheduled_query)
      @query = scheduled_query
    end

    def call
      return {success: false, errors: ["Scheduled query is not active"], log: nil} unless query.active?

      ::Current.user = query.created_by
      log = query.scheduled_query_logs.create!(status: :processing, started_at: Time.current)
      results = []
      outputs = []
      query.steps.each.with_index(1) do |step, number|
        response = run_step(step, number, results)
        heading = "Step #{number} · #{step["tool"]}"
        return finish(log, :failed, [*outputs, "#{heading} failed:\n#{text_of(response)}"].join("\n\n")) if response.error?

        # Round-trip through JSON so later placeholders always see string keys.
        results << JSON.parse((response.structured_content || {text: text_of(response)}).to_json)
        outputs << "#{heading}\n#{JSON.pretty_generate(results.last)}"
      end
      finish(log, :success, outputs.join("\n\n"))
    rescue => e
      return {success: false, errors: [e.message], log: nil} unless log

      # Our own errors are explained in their message; only unexpected ones need the backtrace.
      finish(log, :failed, e.is_a?(Catalyst::Error) ? e.message : e.full_message(highlight: false, order: :top))
    end

    private

    attr_reader :query

    def finish(log, status, execution_log)
      log.update!(status:, execution_log:, completed_at: Time.current)
      {success: status == :success, errors: (status == :failed) ? [execution_log] : [], log:}
    end

    # Tools are re-checked at run time: permissions may have changed since the query was saved.
    def run_step(step, number, results)
      name = step["tool"]
      tool = tools.find { |candidate| candidate.tool_name == name }
      raise Catalyst::Error, "Step #{number}: tool #{name} is not available to the query owner" unless tool
      unless allowed_write_tool?(name) || tool.annotations_value&.read_only_hint
        raise Catalyst::Error, "Step #{number}: tool #{name} is not read-only"
      end

      html_keys = (name == ScheduledQuery::EMAIL_TOOL) ? %w[body] : []
      arguments = ScheduledQuery::Template.new(results).render(step["arguments"], html_keys:)
      tool.call(**arguments.deep_symbolize_keys)
    end

    def allowed_write_tool?(name)
      [ScheduledQuery::EXPORT_TOOL, ScheduledQuery::EMAIL_TOOL].include?(name)
    end

    def tools
      @tools ||= begin
        Catalyst::Mcp::Server.build_tools!
        Catalyst::Mcp::Server.tools_for(query.created_by)
      end
    end

    def text_of(response)
      entry = response.content&.first
      (entry && (entry[:text] || entry["text"])).presence || response.structured_content.to_json
    end
  end
end

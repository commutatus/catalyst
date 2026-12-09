# frozen_string_literal: true

class Catalyst::ScheduledQuery::WorkflowDiagram
  def initialize(query)
    @query = query
  end

  def to_component_args
    source = query.workflow.presence if query.workflow.to_s.include?("flowchart")
    steps = source ? [trigger_step] : [trigger_step, *Array(query.steps).map { |step| step_node(step) }, results_step].compact
    {steps:, source:, animated: query.active?, error_text: "This workflow couldn't be drawn. Check the Mermaid text on the query."}
  end

  private

  attr_reader :query

  def trigger_step
    {title: query.cron_description || query.formatted_cron_string, subtitle: query.active? ? "Runs automatically" : "Paused",
     icon: "clock", tone: query.active? ? :warning : :muted, shape: :pill}
  end

  def step_node(step)
    tool = step["tool"].to_s
    arguments = step["arguments"].to_h
    case tool
    when Catalyst::ScheduledQuery::EMAIL_TOOL
      {title: "Sends an email", subtitle: email_summary(arguments), icon: "envelope", tone: :success}
    when Catalyst::ScheduledQuery::EXPORT_TOOL
      {title: model_name(arguments["associated_model_name"]), subtitle: ["Emails an Excel file to #{owner}", *argument_summary(arguments)],
       icon: "file-excel", tone: :success}
    else
      {title: tool_title(tool), subtitle: [tool_action(tool), *argument_summary(arguments)], icon: "database", tone: :info}
    end
  end

  # Runs that end in a read only leave their results in the log.
  def results_step
    last_tool = Array(query.steps).last.to_h["tool"]
    return if [Catalyst::ScheduledQuery::EMAIL_TOOL, Catalyst::ScheduledQuery::EXPORT_TOOL].include?(last_tool)

    {title: "Saves the results", subtitle: "Kept in the run log", icon: "book", tone: :success}
  end

  def tool_title(tool)
    name = tool.sub(/_(list|get|aggregate)\z/, "").humanize
    case tool
    when /_list\z/ then name.pluralize
    when /_aggregate\z/ then "#{name} totals"
    else name
    end
  end

  def tool_action(tool)
    case tool
    when /_list\z/ then "Gets the list"
    when /_get\z/ then "Looks up one record"
    else "Adds up the numbers"
    end
  end

  def email_summary(arguments)
    lines = ["“#{readable(arguments["subject"])}”", "To #{owner}"]
    cc = Array(arguments["cc"]).compact_blank
    lines << "Copy to #{cc.join(", ")}" if cc.any?
    lines
  end

  def argument_summary(arguments)
    filters = arguments["filters"].presence || parse_json(arguments["filters_json"])
    lines = filters.to_h.map { |key, value| "#{key.to_s.humanize}: #{Array(value).join(", ")}" }
    if arguments["sort_column"].present?
      direction = (arguments["sort_direction"] == "desc") ? "descending" : "ascending"
      lines << "Sorted by #{arguments["sort_column"].to_s.humanize(capitalize: false)}, #{direction}"
    end
    lines << "Up to #{arguments["per_page"]}" if arguments["per_page"].present?
    lines
  end

  def readable(text)
    text.to_s.gsub(Catalyst::ScheduledQuery::Template::PLACEHOLDER) do
      "[#{Regexp.last_match(2).split(".").last.to_s.humanize(capitalize: false).presence || "result"}]"
    end
  end

  def model_name(name)
    name = name.to_s
    name.safe_constantize&.model_name&.human&.pluralize || name.demodulize.titleize.pluralize.presence || "Records"
  end

  def owner
    query.created_by&.email || "the query owner"
  end

  def parse_json(value)
    value.present? ? JSON.parse(value) : {}
  rescue JSON::ParserError
    {}
  end
end

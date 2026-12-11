module Mcp
  module Prompts
    class ExpenseReportPrompt < Catalyst::Mcp::Prompts::Base
      prompt_name "expense_report"
      title "Expense report"
      description "Build a report of expense totals, optionally broken down by a field and compared across periods."
      arguments [
        argument("metric", "What to measure, e.g. \"total reimbursed amount\".", required: true),
        argument("period", "Optional time range, e.g. \"last 30 days\" or \"2026-11\"."),
        argument("group_by", "Optional field to break the numbers down by, e.g. status."),
        argument("model", "Optional model slug to report on, e.g. expense_claim.")
      ]

      class << self
        def visible_for?(tools)
          tools.any? { |tool| tool.try(:action_suffix).to_s == "aggregate" }
        end

        def instructions(args)
          details = {"Period" => args["period"], "Break down by" => args["group_by"]}.compact_blank
          <<~TEXT
            Build a report on: #{args["metric"]}
            #{details.map { |label, value| "#{label}: #{value}" }.join("\n")}

            #{scope_line(args)}
            1. Read the model's aggregate tool schema: it lists the functions (count, sum, avg, min, max), numeric columns and group_by fields it accepts.
            2. Call the aggregate tool for the headline number, then again with group_by for the breakdown.
            3. Never compute totals by listing records; only the aggregate tool counts every record the user can see.
          TEXT
        end
      end
    end
  end
end

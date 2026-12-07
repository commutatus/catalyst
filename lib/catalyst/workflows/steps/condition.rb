module Catalyst
  module Workflows
    module Steps
      # Stops the run before later steps (such as deliver) when the query's result doesn't match, so "send only if there
      # is something new" never emails an empty report. A stopped run is recorded as skipped, not failed.
      class Condition < Base
        RULES = %w[rows_present rows_absent count_at_least count_at_most].freeze
        COUNT_RULES = %w[count_at_least count_at_most].freeze

        describe "Stops the run unless the records found match a rule.",
          when: "#{RULES.join("|")} (default rows_present)",
          value: "whole number, required for count_at_least and count_at_most"

        def call(context)
          return {passed: true, total_count: context.total_count} if passes?(context.total_count)

          context.halt!(halt_reason(context.total_count))
          {passed: false, total_count: context.total_count}
        end

        private

        def rule = config.fetch("when", "rows_present")

        def validate
          return error("when must be one of #{RULES.to_sentence(last_word_connector: " or ")}") unless RULES.include?(rule)
          return unless COUNT_RULES.include?(rule)

          value = config["value"]
          error("value must be a whole number of 0 or more for #{rule}") unless value.is_a?(Integer) && value >= 0
        end

        def halt_reason(count)
          case rule
          when "rows_present" then "no records matched"
          when "rows_absent" then "#{count} records matched"
          else "#{count} records matched, rule was #{rule.humanize(capitalize: false)} #{config["value"]}"
          end
        end

        # Decides whether the run continues, given how many records the query step found (its total, not just the rows
        # it read). `rule` is one of RULES and, for the count rules, config["value"] is a validated Integer.
        def passes?(count)
          case rule
          when "rows_present" then count.positive?
          when "rows_absent" then count.zero?
          when "count_at_least" then count >= config["value"]
          when "count_at_most" then count <= config["value"]
          end
        end
      end
    end
  end
end

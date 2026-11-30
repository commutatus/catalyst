# frozen_string_literal: true

module Catalyst
  # Adds `fast_count` to ActiveRecord relations (and to model classes, which
  # delegate it to `all`). Returns the planner's row estimate from Postgres's
  # EXPLAIN (no ANALYZE, so the query isn't run), or nil when there's no
  # estimate, e.g. on other databases, where the EXPLAIN syntax fails. When the
  # caller is already inside a transaction, the EXPLAIN runs in a savepoint so
  # a failure can't abort it; otherwise it runs bare to skip BEGIN/COMMIT
  # round-trips.
  module RecordRelation
    def fast_count
      sql = unscope(:order, :limit, :offset).to_sql
      if klass.connection.open_transactions.positive?
        klass.transaction(requires_new: true) { explain_plan_rows(sql) }
      else
        explain_plan_rows(sql)
      end
    rescue ActiveRecord::StatementInvalid, JSON::ParserError
      nil
    end

    private

    def explain_plan_rows(sql)
      plan = connection.select_value("EXPLAIN (FORMAT JSON) #{sql}")
      JSON.parse(plan).dig(0, "Plan", "Plan Rows")&.to_i
    end
  end
end

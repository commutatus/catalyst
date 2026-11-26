module QueryCounterHelper
  IGNORED_QUERY_NAMES = %w[SCHEMA TRANSACTION].freeze

  def count_queries(&block)
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      queries << payload unless payload[:cached] || IGNORED_QUERY_NAMES.include?(payload[:name])
    end
    block.call
    queries
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def query_count(&block)
    count_queries(&block).size
  end
end

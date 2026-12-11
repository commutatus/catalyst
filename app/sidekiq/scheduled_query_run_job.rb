# frozen_string_literal: true

class ScheduledQueryRunJob
  include Sidekiq::Worker

  sidekiq_options queue: :ct_cron, retry: false

  def perform(scheduled_query_id)
    query = Catalyst::ScheduledQuery.find_by(id: scheduled_query_id)
    return unless query

    result = Catalyst::ScheduledQueryExecutionService.call(scheduled_query: query)
    Sidekiq.logger.error "[scheduled-query] #{query.name}: #{result[:errors].join(", ")}" unless result[:success]
  end
end

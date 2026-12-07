# Retries are off on purpose: a retried run could deliver the same report twice. Failures are recorded on the run and
# the dispatcher's recovery handles workers that die mid-run.
class Catalyst::WorkflowRunWorker
  include Sidekiq::Worker

  sidekiq_options queue: Catalyst::Workflows::QUEUE, retry: false

  def perform(run_id)
    Catalyst::Workflows::Execution.perform(run_id)
  end
end

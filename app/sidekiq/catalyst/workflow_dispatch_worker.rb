class Catalyst::WorkflowDispatchWorker
  include Sidekiq::Worker

  sidekiq_options queue: Catalyst::Workflows::QUEUE, retry: false

  def perform
    Catalyst::Workflows::Dispatcher.call
  end
end

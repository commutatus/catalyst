# frozen_string_literal: true

class Catalyst::SchedulerDispatchWorker
  include Sidekiq::Worker

  sidekiq_options queue: Catalyst::Scheduling::DISPATCHER_QUEUE, retry: false

  def perform
    Catalyst::Scheduling::Dispatcher.call
  end
end

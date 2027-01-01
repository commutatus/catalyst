class Catalyst::BotReplyJob < ApplicationJob
  RUN_WAIT = 15.seconds

  queue_as { Catalyst::PlatformSettings.fetch("catalyst-ai-queue", "default") }

  def perform(conversation_id)
    conversation = Catalyst::BotConversation.find_by(id: conversation_id)
    return if conversation.nil?
    return retry_job(wait: RUN_WAIT) if conversation.running?

    Catalyst::CtBotReplyService.call(conversation)
  end
end

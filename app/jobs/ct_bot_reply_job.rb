class CtBotReplyJob < ApplicationJob
  RUN_WAIT = 15.seconds

  queue_as { CmAdmin::PlatformSettings.fetch("ct-bot-queue", "default") }

  def perform(conversation_id)
    conversation = CtBotConversation.find_by(id: conversation_id)
    return if conversation.nil?
    return retry_job(wait: RUN_WAIT) if conversation.running?

    CmAdmin::CtBotReplyService.call(conversation)
  end
end

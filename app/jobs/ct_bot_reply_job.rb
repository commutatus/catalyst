class CtBotReplyJob < ApplicationJob
  queue_as { CmAdmin::PlatformSettings.fetch("ct-bot-queue", "default") }

  def perform(reply_id)
    reply = CtBotMessage.find_by(id: reply_id)
    CmAdmin::CtBotReplyService.call(reply) if reply
  end
end

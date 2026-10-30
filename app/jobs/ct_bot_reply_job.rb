class CtBotReplyJob < ApplicationJob
  queue_as { PLATFORM_SETTINGS["ct-bot-queue"].presence || "default" }

  def perform(reply_id)
    reply = CtBotMessage.find_by(id: reply_id)
    CmAdmin::CtBotReplyService.call(reply) if reply
  end
end

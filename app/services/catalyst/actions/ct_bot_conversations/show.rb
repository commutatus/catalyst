module Catalyst
  module Actions
    module CtBotConversations
      class Show < Actions::Base
        def call
          respond(html: {partial: "catalyst/chat_widget/chat", locals: ct_bot_chat_locals(ct_bot_conversation)})
        end
      end
    end
  end
end

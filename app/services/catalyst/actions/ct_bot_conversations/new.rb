module Catalyst
  module Actions
    module CtBotConversations
      class New < Actions::Base
        def call
          respond(html: {partial: "catalyst/chat_widget/chat", locals: ct_bot_chat_locals(nil)})
        end
      end
    end
  end
end

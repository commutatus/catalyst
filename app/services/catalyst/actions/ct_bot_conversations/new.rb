module Catalyst
  module Actions
    module CtBotConversations
      class New < Actions::Base
        def call
          respond(html: {partial: "catalyst/chat_widget/chat", locals: {conversation: nil, messages: [], pagy: nil}})
        end
      end
    end
  end
end

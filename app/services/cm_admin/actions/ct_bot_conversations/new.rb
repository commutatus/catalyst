module CmAdmin
  module Actions
    module CtBotConversations
      class New < Actions::Base
        def call
          respond(html: {partial: "cm_admin/chat_widget/chat", locals: {conversation: nil, messages: [], pagy: nil}})
        end
      end
    end
  end
end

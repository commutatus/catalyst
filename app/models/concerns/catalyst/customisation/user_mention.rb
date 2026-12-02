module Catalyst
  module Customisation::UserMention
    extend ActiveSupport::Concern

    # Override in host app to change or disable the email sent when a user is mentioned.
    def send_email_to_mentioned_user
      subject = "💬 New Comment on #{mentionable.commentable_type}"

      Catalyst.send_email(
        to: mentioned.email,
        subject: subject,
        partial_file_path: "catalyst/mailers/comments/mention_notification",
        partial_locals: {comment: mentionable},
        button_text: "View Comments",
        button_link: mentionable.ct_link
      )
    end
  end
end

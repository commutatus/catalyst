module MentionNotifiable
  extend ActiveSupport::Concern

  included do
    def send_email_to_mentioned_user
      subject = "💬 New Comment on #{mentionable.commentable_type}"

      CmAdmin.send_email(
        to: mentioned.email,
        subject: subject,
        partial_file_path: 'cm_admin/mailers/comments/mention_notification',
        partial_locals: {
          recipient_first_name: mentioned.first_name,
          comment: mentionable
        },
        button_text: 'View Comments',
        button_link: mentionable.cm_link
      )
    end
  end
end

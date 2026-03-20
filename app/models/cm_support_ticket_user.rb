class CmSupportTicketUser < ApplicationRecord
  belongs_to :cm_support_ticket
  belongs_to :user

  after_commit :send_email_to_assignee

  def send_email_to_assignee
    return if user.id == Current.user&.id

    subject = "📌 Support Ticket [##{cm_support_ticket.id}] Assigned to You"

    CmAdmin.send_email(
      to: user.email,
      subject: subject,
      partial_file_path: "cm_admin/mailers/cm_support_ticket/user_notification",
      partial_locals: { cm_support_ticket: },
      button_text: "View Ticket",
      button_link: cm_support_ticket.cm_link
    )
  end
end

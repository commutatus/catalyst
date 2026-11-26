class Catalyst::SupportTicketEmployee < ApplicationRecord
  self.table_name = "ct_support_ticket_employees"

  belongs_to :cm_support_ticket, class_name: "Catalyst::SupportTicket", foreign_key: :ct_support_ticket_id
  belongs_to :employee, class_name: "Employee", foreign_key: "employee_id"

  after_commit :send_email_to_assignee

  def send_email_to_assignee
    return unless Catalyst.bridge_platform?
    return if employee.id == Current.user&.id

    subject = "📌 Support Ticket [##{cm_support_ticket.id}] Assigned to You"

    Catalyst.send_email(
      to: employee.email,
      subject: subject,
      partial_file_path: "catalyst/mailers/cm_support_ticket/user_notification",
      partial_locals: {cm_support_ticket:},
      button_text: "View Ticket",
      button_link: cm_support_ticket.cm_link
    )
  end
end

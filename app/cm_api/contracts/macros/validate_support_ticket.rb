Dry::Validation.register_macro(:validate_support_ticket) do
  cm_support_ticket = CmSupportTicket.find_by(id: value)
  key.failure("Invalid Support ticket ID - #{value}") unless cm_support_ticket.present?
end

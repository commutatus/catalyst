module Catalyst
  module SupportTicketHelper
    def priority_options(_record, _field)
      ::Catalyst::SupportTicket.priorities.keys.map { |key| [key.humanize, key] }
    end

    def installation_list_for_select(_record = nil, _field = nil)
      ::CatalystInstallation.all.map { |installation| [installation.installation_name, installation.id] }
    end

    def link_to_project(record = nil, _field = nil)
      return "Link Project with Installation" if record.catalyst_installation.project.nil?

      link_to record.catalyst_installation.project.name, catalyst.ct_show_project_path(record.catalyst_installation.project)
    end

    def link_to_platform_ticket(record = nil, _field = nil)
      platform_ticket_url = "#{record.catalyst_installation.project_url}/ct_support_tickets/#{record.platform_ticket_id}"
      link_to record.platform_ticket_id, platform_ticket_url
    end
  end
end

module Catalyst
  module SupportTicketHelper
    def priority_options(_record, _field)
      ::Catalyst::SupportTicket.priorities.keys.map { |key| [key.humanize, key] }
    end

    def installation_list_for_select(_record = nil, _field = nil)
      ::CmAdminInstallation.all.map { |installation| [installation.installation_name, installation.id] }
    end

    def link_to_project(record = nil, _field = nil)
      return "Link Project with Installation" if record.cm_admin_installation.project.nil?

      link_to record.cm_admin_installation.project.name, catalyst.cm_show_project_path(record.cm_admin_installation.project)
    end

    def link_to_platform_ticket(record = nil, _field = nil)
      platform_ticket_url = "#{record.cm_admin_installation.project_url}/cm_support_tickets/#{record.platform_ticket_id}"
      link_to record.platform_ticket_id, platform_ticket_url
    end
  end
end

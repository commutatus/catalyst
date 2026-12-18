module Catalyst
  module ApiTokenDecorator
    MCP_SETUP_GUIDE_URL = "https://docs.google.com/document/d/1BRMDEIeXnXrdLMs-fpwqaZwDDlbdAv-8LqJs7e_-MVc/edit?tab=t.0#heading=h.xhqjajc228oy".freeze

    INDEX_DESCRIPTION = <<~HTML.freeze
      <br />
      <p><strong>MCP Setup &amp; Documentation</strong></p>
      <p>Use the following guide to set up your MCP connection.</p>
      <ol>
        <li><a href="#{MCP_SETUP_GUIDE_URL}" target='_blank'>Catalyst – MCP Setup Guide</a>
          <ul>
            <li>A step-by-step guide to setting up and configuring the MCP connection.</li>
          </ul>
        </li>
      </ol>
    HTML
  end
end

Rails.application.config.to_prepare do
  next unless defined?(Catalyst::ApiToken)

  admin_model = Catalyst.config.catalyst_models.find { |m| m.ar_model == Catalyst::ApiToken }
  next unless admin_model

  index_action = admin_model.available_actions.find { |a| a.name == "index" }
  index_action&.page_description = Catalyst::ApiTokenDecorator::INDEX_DESCRIPTION
end

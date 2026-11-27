module Catalyst
  module ApiTokenDecorator
    MCP_SETUP_GUIDE_URL = "https://docs.google.com/document/d/1BRMDEIeXnXrdLMs-fpwqaZwDDlbdAv-8LqJs7e_-MVc/edit?tab=t.0#heading=h.xhqjajc228oy".freeze
    MCP_DATA_GUIDE_URL = "https://drive.google.com/file/d/156tYJd61PWU8hpyo2166WeKHbsKKf5Mk/view?usp=drive_link".freeze

    INDEX_DESCRIPTION = <<~HTML.freeze
      <br />
      <p><strong>MCP Setup &amp; Documentation</strong></p>
      <p>Use the following resources to set up your MCP connection and explore the data and insights
        available through the accessible modules.</p>
      <ol>
        <li><a href="#{MCP_SETUP_GUIDE_URL}" target='_blank'>Catalyst – MCP Setup Guide</a>
          <ul>
            <li>A step-by-step guide to setting up and configuring the MCP connection.</li>
          </ul>
        </li>
        <li><a href="#{MCP_DATA_GUIDE_URL}" target='_blank'>DRE DMS v2 – MCP Data Guide (October 2026)</a>
          <ul>
            <li>A reference guide listing the modules accessible through MCP, along with example questions
              and potential insights for each module.</li>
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

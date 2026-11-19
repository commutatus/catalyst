require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "cm-admin host app checks", type: :request do
  # Fixed in #1900 and #1901; remove once both are merged.
  known_config_issues = [/\ACmSupportTicket /, /\ACmPrompt action :index filter :category_ids/]

  it_behaves_like "a valid cm_admin configuration", ignore: known_config_issues
  it_behaves_like "cm_admin pages render", skip: ["CmSupportTicket"]
end

require "rails_helper"
require "cm_admin/testing/rspec"

# This file is what a host app adds: no per-model code, only the exceptions it has decided to accept.
RSpec.describe "cm-admin host app checks" do
  # Findings from the first run, recorded in docs/proposals/host-app-testing-strategy.md.
  known_config_issues = [
    /\ACmSupportTicket /,
    /\ACmPrompt action :index filter :category_ids/,
    /action :history: .* has no #versions/
  ]
  models_without_paper_trail = CmAdmin::Testing.models.reject { |cm_model| cm_model.ar_model.method_defined?(:versions) }
  known_broken_pages = models_without_paper_trail.map { |cm_model| "#{cm_model.name}#history" }

  it_behaves_like "a valid cm_admin configuration", ignore: known_config_issues

  describe "pages", type: :request do
    include Warden::Test::Helpers

    before do
      role = CmAdmin::Testing.grant_full_access(FactoryBot.create(:cm_role))
      login_as(FactoryBot.create(:user, cm_role: role), scope: :user)
    end

    def cm_admin_record_for(cm_model)
      case cm_model.name
      when "LeaveRequest"
        balance = FactoryBot.create(:employee_leave_balance)
        FactoryBot.create(:leave_request, user: balance.user, leave_type: balance.leave_type)
      else
        factory = cm_model.name.underscore.to_sym
        FactoryBot.create(factory) if FactoryBot.factories.registered?(factory)
      end
    end

    it_behaves_like "cm_admin pages render", skip: known_broken_pages + ["CmSupportTicket"]
  end
end

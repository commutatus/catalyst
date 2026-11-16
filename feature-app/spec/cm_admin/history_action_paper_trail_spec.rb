require "rails_helper"

RSpec.describe "History action and PaperTrail", type: :request do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  def history_action?(model_name)
    CmAdmin::Model.find_by(name: model_name).available_actions.any? { |action| action.name == "history" }
  end

  describe "registered models" do
    it "offers history only on models that declare has_paper_trail" do
      models_without_versions = CmAdmin.config.cm_admin_models.select do |model|
        history_action?(model.name) && !model.ar_model.method_defined?(:versions)
      end

      expect(models_without_versions.map(&:name)).to be_empty
    end

    it "does not offer history on a model without PaperTrail" do
      expect(Job.method_defined?(:versions)).to be(false)
      expect(history_action?("Job")).to be(false)
      expect(CmAdmin::Engine.routes.url_helpers).not_to respond_to(:cm_history_job_path)
    end

    it "sees has_paper_trail declared after the cm_admin concern is included" do
      model_source = CmAdmin::Engine.root.join("app/models/cm_role.rb").read
      expect(model_source.index("include CmAdmin::CmRole")).to be < model_source.index("has_paper_trail")

      expect(history_action?("CmRole")).to be(true)
      expect(CmAdmin::Engine.routes.url_helpers).to respond_to(:cm_history_cm_role_path)
    end

    it "keeps history for models whose concern requests it explicitly with PaperTrail" do
      expect(history_action?("CtBotConversation")).to be(true)
    end
  end

  describe "CmAdmin::Model#actions" do
    let(:model_names) { [] }

    after do
      model_names.each do |name|
        CmAdmin::Model.delete_entity(name)
        %W[#{name}Controller #{name}Policy].each { |const| CmAdmin.send(:remove_const, const) if CmAdmin.const_defined?(const, false) }
        CmAdmin.constants.grep(/\A#{name}Policy.+Scope\z/).each { |const| CmAdmin.send(:remove_const, const) }
      end
    end

    def build_model(name, paper_trail:, &block)
      ar_class = Class.new(ApplicationRecord) do
        self.table_name = "constants"
        has_paper_trail if paper_trail
      end
      stub_const(name, ar_class)
      model_names << name
      CmAdmin::Model.new(ar_class, &block)
    end

    it "sees has_paper_trail declared after the deferred cm_admin block" do
      ar_class = Class.new(ApplicationRecord) { self.table_name = "constants" }
      stub_const("HistoryProbeDeferred", ar_class)
      model_names << "HistoryProbeDeferred"
      ar_class.class_eval do
        cm_admin { actions only: %i[index show history] }
        has_paper_trail
      end

      CmAdmin.initialize_pending_model(ar_class)

      expect(history_action?("HistoryProbeDeferred")).to be(true)
    end

    it "drops history from the defaults when the model has no PaperTrail" do
      model = build_model("HistoryProbeDefault", paper_trail: false)

      expect(model.available_actions.map(&:name)).to include("index", "show")
      expect(model.available_actions.map(&:name)).not_to include("history")
    end

    it "keeps history in the defaults when the model has PaperTrail" do
      model = build_model("HistoryProbeTracked", paper_trail: true)

      expect(model.available_actions.map(&:name)).to include("history")
    end

    it "raises a clear error when history is requested explicitly without PaperTrail in development or test" do
      expect { build_model("HistoryProbeExplicit", paper_trail: false) { actions only: %i[index show history] } }
        .to raise_error(CmAdmin::Error, /HistoryProbeExplicit lists :history.*has_paper_trail/)
    end

    it "drops an explicitly requested history action without PaperTrail and logs a warning in production" do
      allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
      allow(Rails.logger).to receive(:warn)

      model = build_model("HistoryProbeExplicitProduction", paper_trail: false) { actions only: %i[index show history] }

      expect(model.available_actions.map(&:name)).to contain_exactly("index", "show")
      expect(Rails.logger).to have_received(:warn).with(/HistoryProbeExplicitProduction lists :history.*has_paper_trail.*skipped/)
    end

    it "keeps an explicitly requested history action with PaperTrail" do
      model = build_model("HistoryProbeExplicitTracked", paper_trail: true) { actions only: %i[index show history] }

      expect(model.available_actions.map(&:name)).to contain_exactly("index", "show", "history")
    end
  end

  describe "pages" do
    before { login_as(user, scope: :user) }

    context "with a model without PaperTrail" do
      let(:job) { FactoryBot.create(:job) }

      it "has no history route" do
        get "/cm_admin/jobs/#{job.id}/history"

        expect(response).to have_http_status(:not_found)
      end

      it "renders the show page without a history tab" do
        get "/cm_admin/jobs/#{job.id}"

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include("/cm_admin/jobs/#{job.id}/history")
      end

      it "does not grant a history permission through the full-permissions role" do
        expect(user.cm_role.cm_permissions.where(ar_model_name: "Job", action_name: "history")).to be_empty
      end

      context "with a stale history permission row" do
        before do
          CmPermission.create!(cm_role: user.cm_role, ar_model_name: "Job", action_name: "history", scope_name: "all")
          user.cm_role.touch
        end

        it "still renders the show page without a history tab" do
          get "/cm_admin/jobs/#{job.id}"

          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include("/cm_admin/jobs/#{job.id}/history")
        end

        it "renders the permissions page without a history checkbox for the model" do
          get "/cm_admin/cm_roles/#{user.cm_role.id}/permissions"

          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include("role_permission[Job][history]")
          expect(response.body).to include("role_permission[CmRole][history]")
        end
      end
    end

    context "with a model with PaperTrail" do
      let(:cm_role) { user.cm_role }

      it "renders the history page" do
        get "/cm_admin/cm_roles/#{cm_role.id}/history"

        expect(response).to have_http_status(:ok)
      end

      it "links to the history tab from the show page" do
        get "/cm_admin/cm_roles/#{cm_role.id}"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("/cm_admin/cm_roles/#{cm_role.id}/history")
      end
    end
  end
end

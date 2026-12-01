require "rails_helper"

RSpec.describe "History action and PaperTrail", type: :request do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  def history_action?(model_name)
    Catalyst::Model.find_by(name: model_name).available_actions.any? { |action| action.name == "history" }
  end

  describe "registered models" do
    it "offers history only on models that declare has_paper_trail" do
      models_without_versions = Catalyst.config.catalyst_models.select do |model|
        history_action?(model.name) && !model.ar_model.method_defined?(:versions)
      end

      expect(models_without_versions.map(&:name)).to be_empty
    end

    it "does not offer history on a model without PaperTrail" do
      expect(Job.method_defined?(:versions)).to be(false)
      expect(history_action?("Job")).to be(false)
      expect(Catalyst::Engine.routes.url_helpers).not_to respond_to(:ct_history_job_path)
    end

    it "sees has_paper_trail declared after the catalyst concern is included" do
      model_source = Catalyst::Engine.root.join("app/models/catalyst/role.rb").read
      expect(model_source.index("include Catalyst::Admin::Role")).to be < model_source.index("has_paper_trail")

      expect(history_action?("Catalyst::Role")).to be(true)
      expect(Catalyst::Engine.routes.url_helpers).to respond_to(:ct_history_ct_role_path)
    end

    it "keeps history for models whose concern requests it explicitly with PaperTrail" do
      expect(history_action?("Catalyst::BotConversation")).to be(true)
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
        expect(user.ct_role.ct_permissions.where(ar_model_name: "Job", action_name: "history")).to be_empty
      end

      context "with a stale history permission row" do
        before do
          Catalyst::Permission.create!(ct_role: user.ct_role, ar_model_name: "Job", action_name: "history", scope_name: "all")
          user.ct_role.touch
        end

        it "still renders the show page without a history tab" do
          get "/cm_admin/jobs/#{job.id}"

          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include("/cm_admin/jobs/#{job.id}/history")
        end

        it "renders the permissions page without a history checkbox for the model" do
          get "/cm_admin/ct_roles/#{user.ct_role.id}/permissions"

          expect(response).to have_http_status(:ok)
          expect(response.body).not_to include("role_permission[Job][history]")
          expect(response.body).to include("role_permission[Catalyst::Role][history]")
        end
      end
    end

    context "with a model with PaperTrail" do
      let(:ct_role) { user.ct_role }

      it "renders the history page" do
        get "/cm_admin/ct_roles/#{ct_role.id}/history"

        expect(response).to have_http_status(:ok)
      end

      it "links to the history tab from the show page" do
        get "/cm_admin/ct_roles/#{ct_role.id}"

        expect(response).to have_http_status(:ok)
        expect(response.body).to include("/cm_admin/ct_roles/#{ct_role.id}/history")
      end
    end
  end
end

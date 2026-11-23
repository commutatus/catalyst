require "rails_helper"
require "tmpdir"

RSpec.describe "Catalyst names for host-facing front-end files" do
  describe CmAdmin::ClientAssets do
    around do |example|
      Dir.mktmpdir do |dir|
        @root = Pathname(dir)
        example.run
      end
    end

    def add_custom_file(path)
      file = @root.join("app/assets", path)
      FileUtils.mkdir_p(file.dirname)
      FileUtils.touch(file)
    end

    it "uses catalyst/ when the host keeps its custom files there" do
      add_custom_file("stylesheets/catalyst/custom.css")
      add_custom_file("javascripts/catalyst/custom.js")

      expect(described_class.logical_path(:stylesheets, root: @root)).to eq("catalyst/custom")
      expect(described_class.precompile_paths(root: @root)).to eq(%w[catalyst/custom.css catalyst/custom.js])
    end

    it "falls back to cm_admin/ for apps set up before the rename" do
      add_custom_file("stylesheets/cm_admin/custom.scss")

      expect(described_class.directory(:stylesheets, root: @root)).to eq("cm_admin")
    end

    it "prefers catalyst/ when both folders have a custom file" do
      add_custom_file("javascripts/cm_admin/custom.js")
      add_custom_file("javascripts/catalyst/custom.js")

      expect(described_class.directory(:javascripts, root: @root)).to eq("catalyst")
    end

    it "resolves each kind on its own" do
      add_custom_file("stylesheets/catalyst/custom.css")
      add_custom_file("javascripts/cm_admin/custom.js")

      expect(described_class.precompile_paths(root: @root)).to eq(%w[catalyst/custom.css cm_admin/custom.js])
    end

    it "defaults to cm_admin/ when the host has no custom files" do
      expect(described_class.directory(:javascripts, root: @root)).to eq("cm_admin")
    end
  end

  describe "the import map" do
    it "pins the host script under both names, pointing at the same file" do
      imports = JSON.parse(Rails.application.importmap.to_json(resolver: ActionController::Base.helpers))["imports"]

      expect(imports["catalyst/custom"]).to be_present
      expect(imports["catalyst/custom"]).to eq(imports["cm_admin/custom"])
      expect(imports["catalyst/custom"]).to include("/cm_admin/custom")
    end
  end

  describe "the asset precompile list" do
    it "includes the host's custom files from the folder they are in" do
      expect(Rails.application.config.assets.precompile).to include("cm_admin/custom.css", "cm_admin/custom.js")
    end
  end

  describe "#catalyst_t" do
    let(:view) { Class.new { include CmAdmin::ViewHelpers::TranslationHelper }.new }

    around do |example|
      original_backend = I18n.backend
      I18n.backend = I18n::Backend::Simple.new
      example.run
    ensure
      I18n.backend = original_backend
    end

    it "uses a catalyst translation first" do
      I18n.backend.store_translations(:en, catalyst: {actions: "Catalyst actions"}, cm_admin: {actions: "Old actions"})

      expect(view.catalyst_t("actions", default: "Actions")).to eq("Catalyst actions")
    end

    it "falls back to a translation under the pre-rename cm_admin scope" do
      I18n.backend.store_translations(:en, cm_admin: {has_one: {add_button: "Add one"}})

      expect(view.catalyst_t("has_one.add_button", default: "Add")).to eq("Add one")
    end

    it "uses the default when neither scope has a translation" do
      expect(view.catalyst_t("edit", default: "Edit")).to eq("Edit")
    end

    it "is available to the engine's views" do
      I18n.backend.store_translations(:en, cm_admin: {has_one: {permission_denied_title: "No access"}})

      html = CmAdmin::ResourceController.render(partial: "cm_admin/main/has_one_permission_denied")

      expect(html).to include("No access", "You do not have permission to view this record.")
    end
  end

  describe "the catalyst layout", type: :request do
    include Warden::Test::Helpers

    around do |example|
      CmAdmin::ApplicationController.layout "catalyst"
      example.run
    ensure
      CmAdmin::ApplicationController.layout "cm_admin"
    end

    before do
      cm_role = FactoryBot.create(:cm_role)
      cm_role.update_permissions("CmPrompt" => {"index" => {"is_checked" => "1", "scope_name" => "all"}})
      cm_role.cm_permissions.reset
      login_as(FactoryBot.create(:user, cm_role:), scope: :user)
      CmPrompt.create!(name: "Estimate a feature")
    end

    it "renders the admin layout around the page" do
      get "/cm_admin/cm_prompts"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("window.cmAdminConfig", "Estimate a feature")
      expect(response.body).to include("cm_admin/custom").and include("catalyst/custom")
    end
  end
end

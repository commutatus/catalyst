require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::TranslationHelper do
  let(:view) { Class.new { include Catalyst::ViewHelpers::TranslationHelper }.new }

  around do |example|
    original_backend = I18n.backend
    I18n.backend = I18n::Backend::Simple.new
    example.run
  ensure
    I18n.backend = original_backend
  end

  describe "#catalyst_t" do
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

      html = Catalyst::ResourceController.render(partial: "catalyst/main/has_one_permission_denied")

      expect(html).to include("No access", "You do not have permission to view this record.")
    end
  end
end

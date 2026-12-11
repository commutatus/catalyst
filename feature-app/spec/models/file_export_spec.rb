require "rails_helper"

RSpec.describe Catalyst::FileExport do
  let(:user) { Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role) }

  before do
    ::Current.user = user
    ::Catalyst::Authorization.load_permissions(user)
    allow(GenerateExportFileJob).to receive(:perform_later)
  end

  after do
    ::Current.reset
    ::Catalyst::Current.reset
  end

  describe "creating an export from bare inputs (file_export_create)" do
    it "builds the export params for the current user and queues the export job" do
      file_export = described_class.create!(associated_model_name: "DemoForm", filters_json: '{"status": "published"}')

      expect(file_export.exported_by).to eq(user)
      expect(file_export.action_name).to eq("export")
      expect(file_export.expires_at).to be_present
      expect(file_export.params).to include("class_name" => "DemoForm", "action_name" => "index")
      expect(file_export.params["filters"]).to eq({"multi_select" => {"status" => ["published"]}})
      expect(file_export.params["columns"]).to include("name", "status")
      expect(GenerateExportFileJob).to have_received(:perform_later).with(file_export)
    end

    it "passes the sort through to the export params" do
      file_export = described_class.create!(associated_model_name: "DemoForm", sort_column: "name", sort_direction: "desc")

      expect(file_export.params["sort"]).to eq({"name" => {"dir" => "desc"}})
    end

    it "rejects models that are not registered with Catalyst" do
      file_export = described_class.new(associated_model_name: "NoSuchModel")

      expect(file_export).not_to be_valid
      expect(file_export.errors[:associated_model_name]).to include("is not a registered Catalyst model")
    end

    it "rejects models without an export action" do
      file_export = described_class.new(associated_model_name: "Catalyst::FileExport")

      expect(file_export).not_to be_valid
      expect(file_export.errors[:associated_model_name]).to include("cannot be exported by you")
    end

    it "rejects filters that are not valid JSON" do
      file_export = described_class.new(associated_model_name: "DemoForm", filters_json: "{nope")

      expect(file_export).not_to be_valid
      expect(file_export.errors[:filters_json]).to include("must be valid JSON")
    end
  end

  it "leaves exports that already carry params untouched" do
    file_export = described_class.create!(associated_model_name: "Catalyst::Role", exported_by: user,
      action_name: "permissions_export", export_type: :custom_export, params: {"role_ids" => [1]})

    expect(file_export.params).to eq({"role_ids" => [1]})
  end

  describe "permissions" do
    it "rejects models the user cannot export, even though params get built" do
      role = Catalyst::Role.create!(name: "File exporter #{SecureRandom.hex(3)}")
      role.ct_permissions.create!(ar_model_name: "Catalyst::FileExport", action_name: "create", scope_name: "all")
      ::Current.user = Catalyst::Testing.create_user(ct_role: role)
      ::Catalyst::Authorization.load_permissions(::Current.user)

      file_export = described_class.new(associated_model_name: "DemoForm")

      expect(file_export).not_to be_valid
      expect(file_export.errors[:associated_model_name]).to include("cannot be exported by you")
    end
  end

  describe "cc" do
    let!(:colleague) { Catalyst::Testing.create_user(email: "Colleague@Example.com") }

    it "stores app users' emails, from a comma-separated string or a list" do
      from_string = described_class.create!(associated_model_name: "DemoForm", cc: " colleague@example.com, ")
      from_list = described_class.create!(associated_model_name: "DemoForm", cc: ["COLLEAGUE@example.com"])

      expect(from_string.cc_emails).to eq(["colleague@example.com"])
      expect(from_list.cc_emails).to eq(["colleague@example.com"])
    end

    it "rejects addresses that don't belong to a user" do
      file_export = described_class.new(associated_model_name: "DemoForm", cc: "colleague@example.com, stranger@gmail.com")

      expect(file_export).not_to be_valid
      expect(file_export.errors[:cc].first).to include("unknown: stranger@gmail.com")
    end

    it "has no cc by default" do
      expect(described_class.create!(associated_model_name: "DemoForm").cc_emails).to eq([])
    end
  end
end

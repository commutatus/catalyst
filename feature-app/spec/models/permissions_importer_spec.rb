require "rails_helper"

RSpec.describe PermissionsImporter do
  let!(:role) { FactoryBot.create(:ct_role) }

  def import(*rows)
    content = CSV.generate do |csv|
      csv << ["Role Name", "Default Redirect Path", "Model Name", "Action Name", "Scope Name"]
      rows.each { |row| csv << [role.name, nil, *row] }
    end
    file_import = instance_double(Catalyst::FileImport, import_file: double(download: content))
    described_class.new(file_import:).tap(&:run!)
  end

  def granted = role.ct_permissions.reload.map { |permission| [permission.ar_model_name, permission.action_name, permission.scope_name] }

  {
    "an unknown model" => ["Kernel", "index", "all"],
    "an action the model doesn't declare" => ["User", "become_admin", "all"],
    "a scope the model doesn't declare" => ["User", "index", "delete_all"]
  }.each do |description, row|
    it "rejects #{description} and imports the valid rows" do
      importer = import(row, ["DemoForm", "index", "all"])

      expect(granted).to eq([["DemoForm", "index", "all"]])
      expect(importer.invalid_rows.map(&:line_number)).to eq([2])
      expect(importer.import_status).to eq(:partial_success)
    end
  end

  it "rejects a model whose permissions are managed by its own policy" do
    allow(Catalyst::Model.find_by(name: "User")).to receive(:override_policy).and_return(true)

    expect(import(["User", "index", "all"]).import_status).to eq(:failed)
    expect(granted).to be_empty
  end

  it "doesn't create a role from a rejected row" do
    content = "Role Name,Default Redirect Path,Model Name,Action Name,Scope Name\nBrand new,,User,index,delete_all\n"
    file_import = instance_double(Catalyst::FileImport, import_file: double(download: content))

    expect { described_class.new(file_import:).run! }.not_to change(Catalyst::Role, :count)
  end

  it "accepts a declared policy scope" do
    import(["Catalyst::FileImport", "index", "only_current_user"])

    expect(granted).to eq([["Catalyst::FileImport", "index", "only_current_user"]])
  end

  it "accepts a tab's associated model scope and the email notifications permission" do
    import(["Catalyst::Role", "permissions", "all"], ["Catalyst::EmailLog", "receive_email_notifications", "all"])

    expect(granted).to contain_exactly(["Catalyst::Role", "permissions", "all"],
      ["Catalyst::EmailLog", "receive_email_notifications", "all"])
  end

  it "reports a partial success when it only changes existing permissions" do
    role.ct_permissions.create!(ar_model_name: "Catalyst::FileImport", action_name: "index", scope_name: "all")

    importer = import(["Catalyst::FileImport", "index", "only_current_user"], ["User", "index", "delete_all"])

    expect(granted).to eq([["Catalyst::FileImport", "index", "only_current_user"]])
    expect(importer.import_status).to eq(:partial_success)
  end

  it "reports a partial success when the valid rows already exist" do
    role.ct_permissions.create!(ar_model_name: "DemoForm", action_name: "index", scope_name: "all")

    expect(import(["DemoForm", "index", "all"], ["User", "index", "delete_all"]).import_status).to eq(:partial_success)
  end

  it "rejects a scope other than all for the email notifications permission" do
    expect(import(["Catalyst::EmailLog", "receive_email_notifications", "delete_all"]).import_status).to eq(:failed)
    expect(granted).to be_empty
  end

  it "imports every permission that the permissions export writes" do
    role.update_permissions(Catalyst.config.catalyst_models.reject(&:override_policy)
      .to_h { |model| Catalyst::Testing::Roles.permission_params(model, :all) })
    exported = PermissionsExportJob.new.send(:generate_xlsx_content, [role.id])
    file_import = instance_double(Catalyst::FileImport, import_file: double(download: exported))
    importer = described_class.new(file_import:)
    role.ct_permissions.delete_all

    importer.run!

    expect(importer.invalid_rows).to be_empty
    expect(granted).to include(["User", "index", "all"], ["Catalyst::Role", "permissions", "all"])
  end
end

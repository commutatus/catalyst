require "rails_helper"

RSpec.describe "Import authorization", type: :request do
  include ActiveJob::TestHelper

  let(:rows) { [[role.name, "User", "index", "all"], [role.name, "User", "edit", "all"]] }

  def permissions_file(rows)
    content = CSV.generate do |csv|
      csv << ["Role Name", "Default Redirect Path", "Model Name", "Action Name", "Scope Name"]
      rows.each { |role_name, *permission| csv << [role_name, nil, *permission] }
    end
    Rack::Test::UploadedFile.new(StringIO.new(content), "text/csv", original_filename: "permissions.csv")
  end

  def import_permissions(**attributes)
    post "/catalyst/ct_roles/import", params: {ct_file_import: {import_file: permissions_file(rows), **attributes}}
    perform_enqueued_jobs(only: FileImportProcessorJob)
  end

  context "when the role has no permissions" do
    let(:role) { catalyst_role }

    before { catalyst_sign_in(role:) }

    it "can't import permissions for itself" do
      expect { import_permissions }.not_to change(Catalyst::FileImport, :count)

      expect(response).to redirect_to("/catalyst/access-denied")
      expect(role.ct_permissions.reload).to be_empty
    end

    it "can't open the import form" do
      get "/catalyst/ct_roles/import"

      expect(response).to redirect_to("/catalyst/access-denied")
    end
  end

  context "when the role has the import permission" do
    let(:role) { catalyst_role(Catalyst::Role => %i[import]) }

    before { catalyst_sign_in(role:) }

    it "opens the import form" do
      get "/catalyst/ct_roles/import"

      expect(response).to have_http_status(:ok)
    end

    it "imports permissions" do
      import_permissions

      expect(Catalyst::FileImport.last).to be_success
      expect(role.ct_permissions.where(ar_model_name: "User").pluck(:action_name)).to contain_exactly("index", "edit", "update")
    end

    it "records the model the import was authorised for, not the submitted one" do
      import_permissions(associated_model_name: "User")

      expect(Catalyst::FileImport.last.associated_model_name).to eq("Catalyst::Role")
    end
  end
end

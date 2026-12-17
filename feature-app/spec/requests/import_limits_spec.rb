require "rails_helper"

RSpec.describe "Import uploads over the limits", type: :request do
  include Warden::Test::Helpers
  include ActiveJob::TestHelper

  before { login_as(FactoryBot.create(:admin_user), scope: :user) }

  after { Warden.test_reset! }

  def upload(filename)
    file = Rack::Test::UploadedFile.new(StringIO.new("Role Name\nA\n"), "text/csv", original_filename: filename)
    post "/catalyst/ct_roles/import", params: {ct_file_import: {import_file: file}}
  end

  it "shows the error on the import form without queuing the import" do
    expect { expect { upload("roles.exe") }.not_to change(Catalyst::FileImport, :count) }
      .not_to have_enqueued_job(FileImportProcessorJob)

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("must be one of these types: csv, tsv, xls, xlsx")
    expect(response.body).to include('name="ct_file_import[import_file]"')
  end

  it "queues a valid file" do
    expect { upload("roles.csv") }.to have_enqueued_job(FileImportProcessorJob)
  end

  it "checks the import permission before the file" do
    catalyst_sign_in(role: catalyst_role)
    upload("roles.exe")

    expect(response).to redirect_to("/catalyst/access-denied")
  end
end

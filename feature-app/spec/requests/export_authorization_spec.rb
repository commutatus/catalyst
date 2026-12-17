require "rails_helper"

RSpec.describe "Export authorization", type: :request do
  include ActiveJob::TestHelper

  let!(:job) { FactoryBot.create(:job) }
  let!(:application) { FactoryBot.create(:job_application, job:) }

  def export(params)
    post "/catalyst/send_export_email", params: {url: "/catalyst/jobs", columns: %w[id]}.merge(params)
  end

  def nested_export_params(child_records: "job_applications")
    {class_name: "Job", associated_class_name: "JobApplication", parent_id: job.id, child_records:,
     action_name: "job_applications"}
  end

  def dashboard_export_params(table_source_method: "recent_activity")
    {class_name: "User", action_name: "dashboard_user", table_source_method:}
  end

  # Runs the export the way GenerateExportFileJob does: as the exporting user, from the stored parameters.
  def generate_as(user, params)
    file_export = FactoryBot.create(:ct_file_export, :custom_export, associated_model_name: params[:class_name],
      exported_by: user, params:)
    Current.user = user
    Catalyst::Authorization.load_permissions
    path = file_export.generate_excel
    File.delete(path) if path && File.exist?(path)
    path
  ensure
    Current.reset
  end

  context "with a role that has export permission" do
    let!(:user) { catalyst_sign_in }

    it "queues a plain index export" do
      expect { export(class_name: "Job", action_name: "index") }.to have_enqueued_job(GenerateExportFileJob)

      expect(response).to have_http_status(:redirect)
      expect(Catalyst::FileExport.last.associated_model_name).to eq("Job")
    end

    it "queues a nested tab export" do
      expect { export(nested_export_params) }.to have_enqueued_job(GenerateExportFileJob)
    end

    it "queues a dashboard table export" do
      expect { export(dashboard_export_params) }.to have_enqueued_job(GenerateExportFileJob)
    end

    it "generates the plain, nested and dashboard exports" do
      expect(generate_as(user, {class_name: "Job", action_name: "index", columns: %w[id]})).to end_with(".xlsx")
      expect(generate_as(user, nested_export_params.merge(columns: %w[id]))).to end_with(".xlsx")
      expect(generate_as(user, dashboard_export_params.merge(columns: %w[email]))).to end_with(".xlsx")
    end

    it "rejects a model that isn't registered with Catalyst" do
      expect { export(class_name: "ActiveRecord::SchemaMigration") }.not_to change(Catalyst::FileExport, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "rejects a child association the tab doesn't declare and leaves the parent untouched" do
      expect { export(nested_export_params(child_records: "destroy")) }.not_to change(Catalyst::FileExport, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(Job.exists?(job.id)).to be(true)
    end

    it "rejects an association the model has but the tab doesn't declare" do
      export(nested_export_params(child_records: "job_questions"))

      expect(response).to have_http_status(:unprocessable_content)
    end

    it "rejects a table source method no dashboard table declares" do
      expect { export(dashboard_export_params(table_source_method: "destroy_all")) }
        .not_to change(Catalyst::FileExport, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(User.exists?(user.id)).to be(true)
    end

    it "rejects an associated_class_name sent without a parent_id" do
      expect { export(class_name: "Job", action_name: "index", associated_class_name: "Catalyst::Role") }
        .not_to change(Catalyst::FileExport, :count)

      expect(response).to have_http_status(:unprocessable_content)
    end

    ["javascript:alert(1)", "https://evil.example.com/catalyst/jobs", "//evil.example.com", "/\\evil.example.com"].each do |url|
      it "rejects the url #{url.inspect}" do
        expect { export(class_name: "Job", action_name: "index", url:) }.not_to change(Catalyst::FileExport, :count)

        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "keeps a same-origin url" do
      export(class_name: "Job", action_name: "index", url: "/catalyst/jobs?page=2")

      expect(Catalyst::FileExport.last.request_path).to eq("/catalyst/jobs?page=2")
    end

    it "only passes filters the action declares to the query" do
      filters = Base64.urlsafe_encode64({string: {undeclared: "x"}}.to_json)
      file_export = FactoryBot.build(:ct_file_export, :custom_export,
        params: {class_name: "Job", action_name: "index", columns: %w[id], filters:})
      decoded = Catalyst::Utils.decode_filter_params(filters)

      permitted = file_export.send(:permitted_export_filters, Catalyst::Model.find_by(name: "Job"),
        Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "Job"), name: "index").filters)

      expect(decoded.dig("string", "undeclared")).to eq("x")
      expect(permitted.dig("string", "undeclared")).to be_nil
    end

    it "denies an export when the policy doesn't define the action" do
      stub_const("Catalyst::JobPolicy", Class.new(ApplicationPolicy))

      expect { export(class_name: "Job", action_name: "index") }.not_to change(Catalyst::FileExport, :count)

      expect(response).to have_http_status(:forbidden)
    end

    it "reports a NoMethodError raised inside the policy instead of denying the export" do
      policy = Class.new(ApplicationPolicy) { define_method(:export?) { nil.undefined_in_policy } }
      stub_const("Catalyst::JobPolicy", policy)
      allow(Catalyst).to receive(:report_error)

      expect { Catalyst::ExportRequest.authorize!(class_name: "Job", action_name: "index") }
        .to raise_error(NoMethodError, /undefined_in_policy/)

      export(class_name: "Job", action_name: "index")

      expect(Catalyst).to have_received(:report_error).with(an_instance_of(NoMethodError), any_args)
      expect(response).not_to have_http_status(:forbidden)
      expect(Catalyst::FileExport.count).to eq(0)
    end

    it "rejects tampered parameters stored on the export when the job runs" do
      expect { generate_as(user, nested_export_params(child_records: "destroy")) }
        .to raise_error(Catalyst::ExportRequest::InvalidRequest)
      expect(Job.exists?(job.id)).to be(true)

      expect { generate_as(user, dashboard_export_params(table_source_method: "destroy_all")) }
        .to raise_error(Catalyst::ExportRequest::InvalidRequest)
      expect(User.exists?(user.id)).to be(true)
    end
  end

  context "with a role that lacks export permission" do
    let!(:user) { catalyst_sign_in(role: catalyst_role(Job => %i[index show job_applications], User => %i[index dashboard_user])) }

    it "denies an index export" do
      expect { export(class_name: "Job", action_name: "index") }.not_to have_enqueued_job(GenerateExportFileJob)

      expect(response).to have_http_status(:forbidden)
      expect(Catalyst::FileExport.count).to eq(0)
    end

    it "denies a nested tab export" do
      export(nested_export_params)

      expect(response).to have_http_status(:forbidden)
    end

    it "denies a dashboard table export" do
      export(dashboard_export_params)

      expect(response).to have_http_status(:forbidden)
    end

    it "denies an export of a model the role has no permissions on" do
      export(class_name: "Catalyst::Role", action_name: "index")

      expect(response).to have_http_status(:forbidden)
    end

    it "fails the job when the stored export wasn't authorised" do
      expect { generate_as(user, {class_name: "Job", action_name: "index", columns: %w[id]}) }
        .to raise_error(Pundit::NotAuthorizedError)
    end
  end

  context "with export permission but not the requested action" do
    let!(:user) { catalyst_sign_in(role: catalyst_role(Job => %i[index show export])) }

    it "allows an index export" do
      expect { export(class_name: "Job", action_name: "index") }.to have_enqueued_job(GenerateExportFileJob)
    end

    it "denies an export of another action's fields" do
      export(class_name: "Job", action_name: "job_applications")

      expect(response).to have_http_status(:forbidden)
      expect(Catalyst::FileExport.count).to eq(0)
    end
  end
end

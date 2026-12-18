require "rails_helper"

RSpec.describe Exportable do
  let(:export) { Catalyst::FileExport.new }
  let(:job_model) { Catalyst::Model.find_by(name: "Job") }
  let(:job_application_model) { Catalyst::Model.find_by(name: "JobApplication") }
  let(:applications_tab) { Catalyst::Models::Action.find_by(job_model, name: "applications") }

  describe "#export_filter_definitions" do
    it "uses the associated model's index filters for associated exports" do
      job = FactoryBot.create(:job)
      matching_user = FactoryBot.create(:user)
      other_user = FactoryBot.create(:user)
      matching_application = FactoryBot.create(:job_application, job:, user: matching_user)
      FactoryBot.create(:job_application, job:, user: other_user)

      filter_definitions = export.send(
        :export_filter_definitions,
        {associated_class_name: "JobApplication"},
        applications_tab
      )
      filtered_records = Catalyst::Models::Filter.filtered_data(
        {single_select: {user_id: matching_user.id.to_s}},
        job.job_applications,
        filter_definitions
      )

      expect(filtered_records).to contain_exactly(matching_application)
    end
  end

  describe "#generate_record_url" do
    let(:job_application) { FactoryBot.create(:job_application) }

    before do
      allow(Rails.application.credentials).to receive(:[]).with(:be_url).and_return("https://be.example.com")
    end

    it "uses the exported record's model route" do
      path = "/catalyst/job_applications/#{job_application.to_param}"
      expect(Catalyst::RouteHelper).to receive(:ct_path)
        .with(:show, job_application_model, job_application.to_param)
        .and_return(path)

      expect(export.send(:generate_record_url, job_application, job_model))
        .to eq("https://be.example.com#{path}")
    end
  end

  describe "#generate_excel" do
    before do
      Current.user = FactoryBot.create(:admin_user)
      Catalyst::Authorization.load_permissions(Current.user)
    end

    after { Current.reset }

    it "writes cells starting with = as text, whatever the global caxlsx setting is" do
      FactoryBot.create(:job, title: "=1+1")
      allow(Axlsx).to receive(:escape_formulas).and_return(false)
      export = Catalyst::FileExport.new(params: {class_name: "Job", action_name: "index", columns: ["title"]})
      path = export.generate_excel
      sheet = Zip::File.open(path) { |zip| zip.read("xl/worksheets/sheet1.xml") }

      expect(sheet).to include("<t>=1+1</t>")
      expect(sheet).not_to include("<f>")
    ensure
      File.delete(path) if path && File.exist?(path)
    end

    it "fails instead of exporting every record when the filters are too large" do
      filters = Catalyst::Utils.encode_filter_params({search: "a" * 200.kilobytes})
      export = Catalyst::FileExport.new(params: {class_name: "Job", action_name: "index", columns: ["title"], filters:})

      expect { export.generate_excel }.to raise_error(Catalyst::Utils::FilterParamsTooLargeError)
    end

    it "marks the export failed without raising again, so the job isn't retried" do
      filters = Catalyst::Utils.encode_filter_params({search: "a" * 200.kilobytes})
      file_export = FactoryBot.create(:ct_file_export, params: {class_name: "Job", action_name: "index", columns: ["title"], filters:})

      expect { GenerateExportFileJob.perform_now(file_export) }.not_to raise_error
      expect(file_export.reload).to have_attributes(status: "failed", error_message: "The filters are too large")
    end
  end

  describe PermissionsExportJob do
    it "writes role names starting with = as text" do
      role = FactoryBot.create(:ct_role, name: "=1+1")
      allow(Axlsx).to receive(:escape_formulas).and_return(false)
      content = described_class.new.send(:generate_xlsx_content, [role.id])
      sheet = Zip::File.open_buffer(StringIO.new(content)).read("xl/worksheets/sheet1.xml")

      expect(sheet).to include("<t>=1+1</t>")
      expect(sheet).not_to include("<f>")
    end
  end
end

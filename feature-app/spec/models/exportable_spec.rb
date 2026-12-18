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
    let(:job) { FactoryBot.create(:job) }

    def generate(params)
      Catalyst::FileExport.new(params:).generate_excel
    end

    before do
      Current.user = Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role)
      Catalyst::Authorization.load_permissions
    end

    after do
      FileUtils.rm_f(@path) if @path
      Current.reset
      Catalyst::Current.reset
    end

    it "rejects a class_name that is not a Catalyst model" do
      expect { generate(class_name: "Object") }.to raise_error(ArgumentError, /not a Catalyst model/)
    end

    it "exports a child association that a tab declares" do
      FactoryBot.create(:job_application, job:)

      @path = generate(class_name: "Job", associated_class_name: "JobApplication", parent_id: job.id,
        child_records: "job_applications", action_name: "job_applications", columns: %w[id])

      expect(File.exist?(@path)).to be(true)
    end

    it "does not call a child_records method that no tab declares" do
      expect_any_instance_of(Job).not_to receive(:destroy)

      expect {
        generate(class_name: "Job", associated_class_name: "JobApplication", parent_id: job.id,
          child_records: "destroy", action_name: "job_applications", columns: %w[id])
      }.to raise_error(ArgumentError, /not a tab association/)
    end

    it "exports a table that the dashboard declares" do
      @path = generate(class_name: "User", action_name: "dashboard_user", table_source_method: "recent_activity",
        columns: %w[full_name])

      expect(File.exist?(@path)).to be(true)
    end

    it "does not call a table_source_method that no table declares" do
      expect(User).not_to receive(:delete_all)

      expect {
        generate(class_name: "User", action_name: "dashboard_user", table_source_method: "delete_all", columns: %w[id])
      }.to raise_error(ArgumentError, /not a table/)
    end

    it "writes cells starting with = as text, whatever the global caxlsx setting is" do
      FactoryBot.create(:job, title: "=1+1")
      allow(Axlsx).to receive(:escape_formulas).and_return(false)
      @path = generate(class_name: "Job", action_name: "index", columns: ["title"])
      sheet = Zip::File.open(@path) { |zip| zip.read("xl/worksheets/sheet1.xml") }

      expect(sheet).to include("<t>=1+1</t>")
      expect(sheet).not_to include("<f>")
    end

    it "fails instead of exporting every record when the filters are too large" do
      filters = Catalyst::Utils.encode_filter_params({search: "a" * 200.kilobytes})

      expect { generate(class_name: "Job", action_name: "index", columns: ["title"], filters:) }
        .to raise_error(Catalyst::Utils::FilterParamsTooLargeError)
    end

    it "marks the export failed without raising again, so the job isn't retried" do
      filters = Catalyst::Utils.encode_filter_params({search: "a" * 200.kilobytes})
      file_export = FactoryBot.create(:ct_file_export, exported_by: Current.user,
        params: {class_name: "Job", action_name: "index", columns: ["title"], filters:})

      expect { GenerateExportFileJob.perform_now(file_export) }.not_to raise_error
      expect(file_export.reload).to have_attributes(status: "failed", error_message: "The filters are too large")
    end
  end

  describe "#get_selected_columns" do
    let(:user_model) { Catalyst::Model.find_by(name: "User") }
    let(:dashboard) { Catalyst::Models::Action.find_by(user_model, name: "dashboard_user") }

    it "exports the columns of a dashboard table declared in a top-level section" do
      section = Catalyst::Models::Section.new("Tables", dashboard, user_model, nil, nil, nil) do
        table :recent_activity, associated_model_name: "User" do
          column :email
        end
      end
      allow(user_model).to receive(:available_fields).and_return(dashboard_user: [section])

      columns = export.get_selected_columns(class_name: "User", action_name: "dashboard_user", columns: %w[email],
        table_source_method: "recent_activity", current_action: dashboard)

      expect(columns.map(&:field_name)).to eq([:email])
    end

    it "exports the columns of a dashboard table placed directly on a row" do
      # Row has no table method, so the widget is added directly.
      row = Catalyst::Models::Row.new(dashboard, user_model, nil, nil) {}
      row.widgets << Catalyst::Models::Table.new(:recent_activity, dashboard.name, associated_model_name: "User") do
        column :email
      end
      allow(user_model).to receive(:available_fields).and_return(dashboard_user: [row])

      columns = export.get_selected_columns(class_name: "User", action_name: "dashboard_user", columns: %w[email],
        table_source_method: "recent_activity", current_action: dashboard)

      expect(columns.map(&:field_name)).to eq([:email])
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

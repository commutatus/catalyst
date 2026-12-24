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

  describe "permission scopes" do
    let(:role) { FactoryBot.create(:ct_role) }
    let(:user) { FactoryBot.create(:user, ct_role: role) }
    let(:other_user) { FactoryBot.create(:user) }

    def grant(model_name, scopes)
      scopes.each do |action_name, scope_name|
        FactoryBot.create(:ct_permission, ct_role: role, ar_model_name: model_name, action_name:, scope_name:)
      end
      Current.user = user.tap(&:reload)
      Catalyst::Authorization.load_permissions
    end

    def exported_records(params)
      exported = nil
      file_export = Catalyst::FileExport.new(params:)
      allow(file_export).to receive(:create_workbook) do |_model, records|
        exported = records.to_a
        nil
      end
      file_export.generate_excel
      exported
    end

    after do
      Current.reset
      Catalyst::Current.reset
    end

    context "with an index export" do
      let(:params) { {class_name: "LeaveRequest", action_name: "index", columns: %w[id]} }
      let!(:own_approved) { FactoryBot.create(:leave_request, user:, status: :approved) }
      let!(:own_pending) { FactoryBot.create(:leave_request, user:, start_date: own_approved.start_date.next_week) }
      let!(:other_approved) { FactoryBot.create(:leave_request, user: other_user, status: :approved) }

      it "exports every record when both scopes are all" do
        grant("LeaveRequest", index: "all", export: "all")

        expect(exported_records(params)).to include(own_approved, own_pending, other_approved)
      end

      it "applies the export scope when it is narrower than the index scope" do
        grant("LeaveRequest", index: "all", export: "user_only")

        expect(exported_records(params)).to contain_exactly(own_approved, own_pending)
      end

      it "still applies the index scope when the export scope is all" do
        grant("LeaveRequest", index: "user_only", export: "all")

        expect(exported_records(params)).to contain_exactly(own_approved, own_pending)
      end

      it "exports only the records in both scopes when they differ" do
        grant("LeaveRequest", index: "user_only", export: "approved_or_availed")

        expect(exported_records(params)).to contain_exactly(own_approved)
      end

      it "leaves out selected records outside the export scope" do
        grant("LeaveRequest", index: "all", export: "user_only")
        selected_ids = [own_approved.id, other_approved.id].join(",")

        expect(exported_records(params.merge(selected_ids:))).to contain_exactly(own_approved)
      end
    end

    context "with a dashboard table export" do
      let(:params) do
        {class_name: "User", action_name: "dashboard_user", table_source_method: "recent_activity", columns: %w[email]}
      end
      let(:admin_role) { Catalyst::Role.find_or_create_by!(name: "Admin") }
      let!(:admin) { FactoryBot.create(:user, ct_role: admin_role) }

      it "exports every record when both scopes are all" do
        grant("User", index: "all", dashboard_user: "all", export: "all")

        expect(exported_records(params)).to include(admin, user)
      end

      it "passes only the records in the export scope to the source method" do
        grant("User", index: "all", dashboard_user: "all", export: "admin_role")

        records = exported_records(params)
        expect(records).to include(admin)
        expect(records).not_to include(user)
        expect(records.map(&:ct_role_name).uniq).to eq(["Admin"])
      end
    end

    context "with a tab export" do
      let!(:own_balance) { FactoryBot.create(:employee_leave_balance, user:) }
      let!(:other_balance) { FactoryBot.create(:employee_leave_balance, user: other_user) }

      def tab_params(parent)
        {class_name: "User", action_name: "employee_leave_balances", associated_class_name: "EmployeeLeaveBalance",
         child_records: "employee_leave_balances", parent_id: parent.id, columns: %w[id]}
      end

      it "exports the tab's records when both scopes are all" do
        grant("User", show: "all", employee_leave_balances: "all", export_employee_leave_balances: "all")

        expect(exported_records(tab_params(other_user))).to contain_exactly(other_balance)
      end

      it "applies the scope of the tab's export permission" do
        grant("User", show: "all", employee_leave_balances: "all", export_employee_leave_balances: "user_only")

        expect(exported_records(tab_params(user))).to contain_exactly(own_balance)
        expect(exported_records(tab_params(other_user))).to be_empty
      end

      it "still applies the tab's scope when the export scope is all" do
        grant("User", show: "all", employee_leave_balances: "user_only", export_employee_leave_balances: "all")

        expect(exported_records(tab_params(other_user))).to be_empty
      end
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

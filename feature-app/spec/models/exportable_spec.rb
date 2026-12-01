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
      path = "/cm_admin/job_applications/#{job_application.to_param}"
      expect(Catalyst::RouteHelper).to receive(:ct_path)
        .with(:show, job_application_model, job_application.to_param)
        .and_return(path)

      expect(export.send(:generate_record_url, job_application, job_model))
        .to eq("https://be.example.com#{path}")
    end
  end
end

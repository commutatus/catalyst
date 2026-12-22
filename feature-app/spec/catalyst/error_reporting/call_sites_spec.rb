require "rails_helper"

RSpec.describe "Catalyst error reporting" do
  def single_catalyst_report(reports)
    catalyst_reports = reports.select { |report| report.source == "catalyst" }
    expect(catalyst_reports.size).to eq(1)
    expect(catalyst_reports.first.handled).to be(true)
    catalyst_reports.first
  end

  shared_context "in an app without Airbrake" do
    around do |example|
      example.run
    ensure
      Catalyst::AirbrakeErrorSubscriber.register_if_airbrake_loaded!
    end

    before do
      allow_any_instance_of(Airbrake::Rails::ActiveRecordSubscriber).to receive(:call)
      Rails.error.unsubscribe(Catalyst::AirbrakeErrorSubscriber)
      hide_const("Airbrake")
    end
  end

  describe "Catalyst.report_error" do
    it "reports a handled error with the catalyst source and the given context" do
      error = StandardError.new("boom")

      reports = capture_error_reports { Catalyst.report_error(error, model: "User", record_id: 1) }

      report = single_catalyst_report(reports)
      expect(report.error).to be(error)
      expect(report.context).to include(model: "User", record_id: 1)
    end
  end

  it "reports errors only through Catalyst.report_error" do
    engine_root = Catalyst::Engine.root
    offenders = Dir[engine_root.join("{app,lib}/**/*.{rb,erb,slim}")]
      .reject { |path| path == engine_root.join("lib/catalyst.rb").to_s }
      .select { |path| File.read(path).include?("Rails.error.report") }

    expect(offenders).to be_empty
  end

  it "has no direct Airbrake.notify calls left outside the Airbrake subscriber" do
    engine_root = Catalyst::Engine.root
    offenders = Dir[engine_root.join("{app,lib}/**/*.{rb,erb,slim}")]
      .select { |path| File.read(path).include?("Airbrake.notify") }
      .reject { |path| path.end_with?("airbrake_error_subscriber.rb") }

    expect(offenders).to be_empty
  end

  describe "a failing custom column helper" do
    let(:view) do
      ActionView::Base.empty.tap do |view|
        view.extend(Catalyst::ViewHelpers::FieldDisplayHelper)
        view.define_singleton_method(:failing_helper) { |_record, _field_name| raise "helper failed" }
      end
    end
    let(:field) { Struct.new(:field_name, :field_type, :helper_method).new(:title, :custom, :failing_helper) }
    let(:record) { User.new(id: 42) }

    it "renders the fallback and reports the error with its context" do
      output = nil
      reports = capture_error_reports { output = view.show_field_value(record, field) }

      expect(output).to include("ERR: Contact Support")
      report = single_catalyst_report(reports)
      expect(report.error.message).to eq("helper failed")
      expect(report.context).to include(model: "User", field: :title, record_id: 42)
    end

    context "in an app without Airbrake" do
      include_context "in an app without Airbrake"

      it "renders the fallback" do
        expect(view.show_field_value(record, field)).to include("ERR: Contact Support")
      end
    end
  end

  describe FileImportProcessorJob do
    let(:user) { FactoryBot.create(:user) }
    let!(:file_import) do
      allow(described_class).to receive(:perform_later)
      Catalyst::FileImport.create!(added_by: user, associated_model_name: "User", import_type: :custom_importer,
        importer_class_name: "MissingImporterClass", status: :queued)
    end

    it "reports the failure and marks the import as failed" do
      reports = capture_error_reports { described_class.perform_now(file_import) }

      expect(single_catalyst_report(reports).error).to be_a(NameError)
      expect(file_import.reload).to be_failed
    end

    context "in an app without Airbrake" do
      include_context "in an app without Airbrake"

      it "marks the import as failed" do
        described_class.new.perform(file_import)

        expect(file_import.reload).to be_failed
        expect(file_import.completed_at).to be_present
      end
    end
  end

  describe Catalyst::SendEmailJob do
    before do
      allow(Catalyst.config).to receive(:enable_email_logging).and_return(false)
      allow(Resolv::DNS).to receive(:open).and_return(true)
      allow(Catalyst::Mailer).to receive(:catalyst_email).and_raise(StandardError, "smtp down")
    end

    it "reports delivery failures without an email log" do
      reports = capture_error_reports { described_class.perform_now(to: "someone@example.com", subject: "Hi") }

      expect(single_catalyst_report(reports).error.message).to eq("smtp down")
    end
  end

  describe Catalyst::Actions::Export do
    let(:params) { ActionController::Parameters.new(class_name: "User") }
    let(:action) { described_class.new(action: nil, ar_model: nil, params:, controller: nil) }

    it "reports the failure with the request params" do
      allow(Catalyst::ExportRequest).to receive(:authorize!)
      allow(Catalyst::FileExport).to receive(:create!).and_raise(StandardError, "export failed")

      result = nil
      reports = capture_error_reports { result = action.call }

      expect(result.error.message).to eq("export failed")
      expect(single_catalyst_report(reports).context).to include(params:)
    end
  end

  describe EmailJobNotificationService do
    it "reports failures with a message" do
      service = described_class.new
      allow(service).to receive(:notification_recipients).and_raise(StandardError, "lookup failed")

      reports = capture_error_reports { service.send_email_job_failure(email_log: nil) }

      expect(single_catalyst_report(reports).context).to include(message: "Failed to send email job failure notification")
    end
  end

  describe Catalyst::WebhookEvent do
    it "reports recipient lookup failures with a message" do
      email_log = double("email_log")
      allow(email_log).to receive(:record).and_raise(StandardError, "record missing")

      reports = capture_error_reports do
        expect(described_class.resolve_recipient(email_log, {"Recipient" => "a@example.com"})).to be_nil
      end

      expect(single_catalyst_report(reports).context).to include(message: "Catalyst::WebhookEvent.resolve_recipient failed")
    end
  end

  describe Catalyst::CtWebhookEventHelper do
    let(:view) { ActionView::Base.empty.extend(described_class) }

    it "reports eventable formatting failures and falls back to the type" do
      record = double("event", eventable_type: "Order")
      allow(record).to receive(:eventable).and_raise(NameError, "uninitialized constant Order")

      output = nil
      reports = capture_error_reports { output = view.format_eventable(record, :eventable) }

      expect(output).to eq("Order")
      expect(single_catalyst_report(reports).context).to include(message: "CtWebhookEventHelper#format_eventable failed")
    end
  end
end

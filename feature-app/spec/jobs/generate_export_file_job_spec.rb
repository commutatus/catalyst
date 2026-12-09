require "rails_helper"

RSpec.describe GenerateExportFileJob do
  let(:user) { Catalyst::Testing.create_user }

  def file_export(params)
    Catalyst::FileExport.new(exported_by: user, associated_model_name: "DemoForm", expires_at: 1.day.from_now, params:).tap do |export|
      allow(export).to receive(:export_file).and_return(double(url: "https://files.test/demo.xlsx"))
    end
  end

  before { allow(Catalyst::SendEmailJob).to receive(:perform_later) }

  it "emails the download link to the exporter and copies cc users" do
    described_class.new.send(:send_export_email, file_export({"cc" => ["ann@example.com"]}))

    expect(Catalyst::SendEmailJob).to have_received(:perform_later).with(hash_including(
      to: user.email, cc: ["ann@example.com"], button_link: "https://files.test/demo.xlsx"
    ))
  end

  it "sends no cc when there is none" do
    described_class.new.send(:send_export_email, file_export({"class_name" => "DemoForm"}))

    expect(Catalyst::SendEmailJob).to have_received(:perform_later).with(hash_including(cc: nil))
  end
end

require "rails_helper"

RSpec.describe Catalyst::Actions::Export do
  let(:controller) { Catalyst::ExportsController.new }
  let(:user) { FactoryBot.create(:admin_user) }
  let(:params) { ActionController::Parameters.new(class_name: "DemoForm", url: "/catalyst/demo_forms") }

  def request_with_referer(referer)
    ActionDispatch::TestRequest.create.tap do |request|
      request.env["HTTP_REFERER"] = referer if referer
    end
  end

  before do
    Current.user = user
    Catalyst::Authorization.load_permissions
    allow(controller).to receive(:request).and_return(request_with_referer("/catalyst/demo_forms"))
  end

  after { Current.reset }

  def call
    described_class.new(action: nil, ar_model: nil, params:, controller:).call
  end

  it "creates the export and returns a success banner with a redirect" do
    result = call
    html = result.formats[:html].call

    expect(html[:redirect_to]).to eq("/catalyst/demo_forms")
    banner = html[:banners][:custom_action_success]
    expect(banner[:header]).to eq("Export Queued")
    expect(banner[:body]).to include("View the File Export record")
    expect(Catalyst::FileExport.last.exported_by).to eq(user)
  end

  it "falls back to the file exports index without a referrer" do
    allow(controller).to receive(:request).and_return(request_with_referer(nil))

    expect(call.formats[:html].call[:redirect_to]).to eq("#{Catalyst::Engine.mount_path}/ct_file_exports")
  end

  it "returns an error banner when export creation fails" do
    allow(Catalyst::FileExport).to receive(:create!).and_raise(StandardError, "boom")
    allow(Catalyst).to receive(:report_error)

    html = call.formats[:html].call

    expect(html[:banners].keys).to eq([:custom_action_error])
    expect(html[:banners][:custom_action_error][:header]).to eq("Export Failed")
  end

  it "refuses the export with a 403 when the role lacks export permission" do
    user.ct_role.ct_permissions.where(action_name: "export", ar_model_name: "DemoForm").destroy_all
    Catalyst::Authorization.load_permissions

    expect { call }.not_to change(Catalyst::FileExport, :count)
    expect(call.formats[:html][:status]).to eq(:forbidden)
  end
end

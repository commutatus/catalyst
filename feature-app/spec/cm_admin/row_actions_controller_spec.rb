require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe "DemoForm row actions", :cm_admin, type: :request do
  let(:user) { cm_admin_sign_in }
  let!(:demo_form) { FactoryBot.create(:demo_form, :draft, name: "Draft Record", age: 25, user:) }

  def get_row_actions(id: demo_form.id, referrer: "/cm_admin/demo_forms")
    get "/cm_admin/demo_forms/#{id}/row_actions", params: {referrer:}, headers: {"Accept" => "text/vnd.turbo-stream.html"}
  end

  it "offers the actions the record's state and the user's permissions allow" do
    viewer = FactoryBot.create(:user, cm_role: cm_admin_role(DemoForm => %i[index show approve]))

    expect(demo_form).to offer_action(:edit).and offer_action(:destroy).and offer_action(:approve)
    expect(demo_form).not_to offer_action(:archive)
    expect(demo_form).to offer_action(:approve).to(viewer)
    expect(demo_form).not_to offer_action(:edit).to(viewer)
  end

  context "when referrer contains a cm_bc breadcrumb chain" do
    before { get_row_actions(referrer: "/cm_admin/demo_forms?cm_bc[0][model]=demo_form&cm_bc[0][id]=#{demo_form.id}") }

    it "returns an OK status response" do
      expect(response).to have_http_status(:ok)
    end

    it "renders an edit link that preserves the cm_bc chain" do
      expect(response.body).to include("/cm_admin/demo_forms/#{demo_form.id}/edit")
      expect(response.body).to include("cm_bc%5B0%5D%5Bmodel%5D=demo_form")
      expect(response.body).to include("cm_bc%5B0%5D%5Bid%5D=#{demo_form.id}")
    end
  end

  context "when referrer does not contain a cm_bc breadcrumb chain" do
    before { get_row_actions }

    it "renders an edit link with the referrer but no cm_bc param" do
      expect(response.body).to include("/cm_admin/demo_forms/#{demo_form.id}/edit")
      expect(response.body).to include("referrer=%2Fcm_admin%2Fdemo_forms")
      expect(response.body).not_to include("cm_bc")
    end

    it "returns a turbo stream that updates the row actions list" do
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
      expect(response.body).to include("turbo-stream")
      expect(response.body).to include("row-actions-#{demo_form.id}")
    end
  end

  it "returns a 404 for a missing record" do
    get_row_actions(id: 999_999)

    expect(response).to have_http_status(:not_found)
  end
end

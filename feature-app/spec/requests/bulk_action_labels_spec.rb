require "rails_helper"

RSpec.describe "Bulk action labels", type: :request do
  let(:model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:action) { Catalyst::Models::Action.find_by(model, name: "bulk_approve") }

  before { catalyst_sign_in }

  def menu_label
    get "/catalyst/demo_forms"
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML(response.body).at_css(".bulk-action-item[data-action='bulk_approve']").text.strip
  end

  %i[button modal form_modal].each do |display_type|
    context "with display_type #{display_type.inspect}" do
      before { allow(action).to receive(:display_type).and_return(display_type) }

      it "shows display_name" do
        expect(menu_label).to eq("Approve")
      end

      it "falls back to the action name when display_name is not set" do
        allow(action).to receive(:display_name).and_return(nil)

        expect(menu_label).to eq("Bulk Approve")
      end
    end
  end
end

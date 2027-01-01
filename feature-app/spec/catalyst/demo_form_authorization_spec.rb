require "rails_helper"

RSpec.describe "DemoForm authorization", type: :request do
  context "when the role has no permissions" do
    it_behaves_like "catalyst access", DemoForm, allowed: []
  end

  context "when the role is read-only" do
    it_behaves_like "catalyst access", DemoForm, allowed: %i[index show]
  end

  context "when the role can edit but not destroy" do
    it_behaves_like "catalyst access", DemoForm, allowed: %i[index show new edit]
  end

  context "when the role has every permission" do
    it_behaves_like "catalyst access", DemoForm, allowed: :all, skip: %i[filtered_count]

    it "allows filtered_count as JSON" do
      catalyst_sign_in(role: catalyst_role(DemoForm => %i[filtered_count]))

      get "/catalyst/demo_forms/filtered_count", headers: {"Accept" => "application/json"}

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq("count" => DemoForm.count)
    end
  end

  describe "what an allowed request does" do
    let(:owner) { FactoryBot.create(:user) }
    let!(:demo_form) { FactoryBot.create(:demo_form, user: owner) }

    before { catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show new edit destroy])) }

    it "creates a record" do
      attributes = FactoryBot.attributes_for(:demo_form, user_id: owner.id).slice(:name, :age, :user_id)
      result = catalyst_create(DemoForm, attributes)

      expect(result).to create_record(DemoForm).with(name: attributes[:name], user: owner)
      expect(result.response).to have_http_status(:found)
    end

    it "updates the record" do
      result = catalyst_update(demo_form, name: "Updated Name")

      expect(result).to succeed
      expect(result.response).to have_http_status(:found)
      expect(demo_form.reload.name).to eq("Updated Name")
    end

    it "destroys the record" do
      expect { delete catalyst_path(DemoForm, :destroy, demo_form) }.to change(DemoForm, :count).by(-1)
    end
  end

  describe "Permission Scope Tests" do
    let(:owner) { FactoryBot.create(:user) }
    let!(:published_forms) { FactoryBot.create_list(:demo_form, 2, status: "published", user: owner) }
    let!(:draft_forms) { FactoryBot.create_list(:demo_form, 2, status: "draft", user: owner) }

    before { catalyst_sign_in(role: catalyst_role(DemoForm => {index: :published})) }

    it "lists only the records in the permission scope" do
      index = catalyst_index(DemoForm)

      expect(index).to include_records(published_forms)
      expect(index).not_to include_records(draft_forms)
    end
  end
end

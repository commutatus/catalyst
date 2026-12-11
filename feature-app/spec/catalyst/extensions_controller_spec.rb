require "rails_helper"

RSpec.describe Catalyst::UserController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:default_params) { {use_route: "catalyst/users"} }
  let(:access_denied_path) { "#{Catalyst::Engine.mount_path}/access-denied" }
  let(:admin) { FactoryBot.create(:admin_user) }
  let(:target) { FactoryBot.create(:user, first_name: "Ada", last_name: "Byron", email: "ada@example.com") }

  before do
    Catalyst::Extension.create!(kind: "custom_action", target_model: "User", key: "edit_name", label: "Edit name",
      settings: {fields: %w[first_name last_name]})
    Catalyst::Extension.create!(kind: "dashboard", target_model: "User", key: "people", label: "People",
      settings: {widgets: [{type: "metric", title: "Users"}, {type: "chart", title: "By role", group_by: "ct_role"}]})
    sign_in admin
  end

  def submit_name(**attributes)
    patch :ct_extension, params: default_params.merge(id: target.id, extension_key: "edit_name", user: attributes)
  end

  describe "form extension" do
    it "updates only the fields the extension lists" do
      original_role = target.ct_role_id
      submit_name(last_name: "Lovelace", email: "tampered@example.com", ct_role_id: admin.ct_role_id)

      expect(target.reload).to have_attributes(last_name: "Lovelace", email: "ada@example.com", ct_role_id: original_role)
    end

    it "is denied to users without the edit permission" do
      role = FactoryBot.create(:ct_role)
      %w[index show].each { |action_name| Catalyst::Permission.create!(ct_role: role, ar_model_name: "User", action_name:, scope_name: "all") }
      sign_in FactoryBot.create(:user, ct_role: role)

      submit_name(last_name: "Lovelace")

      expect(response).to redirect_to(access_denied_path)
      expect(target.reload.last_name).to eq("Byron")
    end

    it "returns not found once the extension is deleted" do
      Catalyst::Extension.find_by(key: "edit_name").destroy

      submit_name(last_name: "Lovelace")

      expect(response).to have_http_status(:not_found)
      expect(target.reload.last_name).to eq("Byron")
    end

    it "returns not found for a member extension requested as a collection, or with the wrong verb" do
      get :ct_extension, params: default_params.merge(id: target.id, extension_key: "edit_name")
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "dashboard extension" do
    it "renders lazy widget frames on the extension widget route" do
      get :ct_extension, params: default_params.merge(extension_key: "people")

      expect(response).to have_http_status(:ok)
      widget_ids = response.body.scan(%r{/catalyst/users/ext/people/widget/([a-z0-9_]+)}).flatten
      expect(widget_ids.size).to eq(2)
    end

    it "renders a widget" do
      get :ct_extension, params: default_params.merge(extension_key: "people")
      widget_id = response.body[%r{/catalyst/users/ext/people/widget/([a-z0-9_]+)}, 1]

      get :ct_extension_widget, params: default_params.merge(extension_key: "people", widget_id:)

      expect(response).to have_http_status(:ok)
    end
  end
end

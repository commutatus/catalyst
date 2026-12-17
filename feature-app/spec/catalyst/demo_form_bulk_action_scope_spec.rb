require "rails_helper"

RSpec.describe Catalyst::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "catalyst/demo_forms"} }
  let(:access_denied_path) { "#{Catalyst::Engine.mount_path}/access-denied" }

  let(:owner) { FactoryBot.create(:admin_user) }
  let!(:in_scope_form) { FactoryBot.create(:demo_form, :published, user: owner) }
  let!(:out_of_scope_form) { FactoryBot.create(:demo_form, user: owner, status: :draft) }

  def post_status_update(*demo_forms, **options)
    post :bulk_status_update, params: default_params.merge(selected_ids: demo_forms.map(&:id).join(","), demo_form: {status: "rejected"}), **options
  end

  def sign_in_with_scope(scope_name)
    role = FactoryBot.create(:ct_role)
    Catalyst::Permission.create!(ct_role: role, ar_model_name: "DemoForm", action_name: "index", scope_name: "all")
    Catalyst::Permission.create!(ct_role: role, ar_model_name: "DemoForm", action_name: "bulk_status_update", scope_name:)
    sign_in FactoryBot.create(:user, ct_role: role)
  end

  context "when the bulk action's permission is limited to a scope" do
    before do
      allow(Catalyst::Model.find_by(name: "DemoForm")).to receive(:policy_scopes)
        .and_return([{display_name: "Full Access", scope_name: "all"}, {display_name: "Published", scope_name: "published"}])
      sign_in_with_scope("published")
    end

    it "runs on records inside the scope" do
      post_status_update(in_scope_form)

      expect(response).not_to redirect_to(access_denied_path)
      expect(in_scope_form.reload).to be_rejected
    end

    it "denies a record outside the scope" do
      post_status_update(out_of_scope_form)

      expect(response).to redirect_to(access_denied_path)
      expect(out_of_scope_form.reload).to be_draft
    end

    it "denies the whole request when any selected record is outside the scope" do
      post_status_update(in_scope_form, out_of_scope_form, format: :turbo_stream)

      expect(response).to redirect_to(access_denied_path)
      expect(in_scope_form.reload).to be_published
      expect(out_of_scope_form.reload).to be_draft
    end

    it "denies in bulk execution mode too" do
      action = Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name: "bulk_status_update")
      allow(action).to receive(:execution_mode).and_return(:bulk)

      post_status_update(in_scope_form, out_of_scope_form)

      expect(response).to redirect_to(access_denied_path)
      expect(out_of_scope_form.reload).to be_draft
    end
  end

  context "when the bulk action's permission has full access" do
    before { sign_in_with_scope("all") }

    it "runs on every selected record" do
      post_status_update(in_scope_form, out_of_scope_form)

      expect(in_scope_form.reload).to be_rejected
      expect(out_of_scope_form.reload).to be_rejected
    end
  end
end

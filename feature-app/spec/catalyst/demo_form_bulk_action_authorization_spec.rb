require "rails_helper"

RSpec.describe Catalyst::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:default_params) { {use_route: "catalyst/demo_forms"} }
  let(:access_denied_path) { "#{Catalyst::Engine.mount_path}/access-denied" }
  let(:bulk_action_names) { %w[bulk_publish_with_banner bulk_approve bulk_status_update bulk_delete] }

  let(:owner) { FactoryBot.create(:admin_user) }
  let!(:draft_form) { FactoryBot.create(:demo_form, user: owner, status: :draft) }
  let(:request_params) { default_params.merge(selected_ids: draft_form.id.to_s) }

  def user_with_permissions(*action_names)
    role = FactoryBot.create(:ct_role)
    action_names.each do |action_name|
      Catalyst::Permission.create!(ct_role: role, ar_model_name: "DemoForm", action_name:, scope_name: "all")
    end
    FactoryBot.create(:user, ct_role: role)
  end

  def bulk_action(name) = Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "DemoForm"), name:)

  # Replaces the action's block with a spy, so a denied request is checked even for blocks that don't change records.
  def spy_on_block(name)
    spy = instance_double(Proc, call: nil)
    allow(bulk_action(name)).to receive(:code_block).and_return(spy)
    spy
  end

  shared_examples "a denied bulk action" do
    it "redirects to the access denied page and leaves the records alone" do
      post :bulk_publish_with_banner, params: request_params

      expect(response).to redirect_to(access_denied_path)
      expect(flash[:alert]).to eq("You are not authorized to perform this action.")
      expect(draft_form.reload).to be_draft
    end

    it "denies turbo stream requests too" do
      post :bulk_publish_with_banner, params: request_params, format: :turbo_stream

      expect(response).to redirect_to(access_denied_path)
      expect(draft_form.reload).to be_draft
    end

    it "does not run the block of any bulk action, whatever its display type" do
      bulk_action_names.each do |name|
        block = spy_on_block(name)

        post name.to_sym, params: request_params.merge(demo_form: {status: "published"})

        expect(response).to redirect_to(access_denied_path), "#{name} was not denied"
        expect(block).not_to have_received(:call)
      end
    end

    it "does not run a block in bulk execution mode" do
      allow(bulk_action("bulk_approve")).to receive(:execution_mode).and_return(:bulk)
      block = spy_on_block("bulk_approve")

      post :bulk_approve, params: request_params

      expect(response).to redirect_to(access_denied_path)
      expect(block).not_to have_received(:call)
    end
  end

  context "when the role has permissions, but not for the bulk action" do
    before { sign_in user_with_permissions("index", "show", "edit") }

    it_behaves_like "a denied bulk action"

    it "denies a bulk action the role lacks even when it is granted another one" do
      sign_in user_with_permissions("index", "bulk_approve")

      post :bulk_publish_with_banner, params: request_params

      expect(response).to redirect_to(access_denied_path)
      expect(draft_form.reload).to be_draft
    end
  end

  context "when the role has no permissions at all" do
    before { sign_in user_with_permissions }

    it_behaves_like "a denied bulk action"
  end

  context "when the role is granted the bulk action" do
    before { sign_in user_with_permissions("index", *bulk_action_names) }

    it "runs the action" do
      post :bulk_publish_with_banner, params: request_params

      expect(response).not_to redirect_to(access_denied_path)
      expect(draft_form.reload).to be_published
    end

    it "runs the action for turbo stream requests" do
      post :bulk_publish_with_banner, params: request_params, format: :turbo_stream

      expect(response).to have_http_status(:see_other)
      expect(draft_form.reload).to be_published
    end

    it "runs a form modal bulk action" do
      post :bulk_status_update, params: request_params.merge(demo_form: {status: "published"})

      expect(response).not_to redirect_to(access_denied_path)
      expect(draft_form.reload).to be_published
    end

    it "runs the block once per record in individual mode and once in bulk mode" do
      block = spy_on_block("bulk_approve")
      post :bulk_approve, params: request_params
      expect(block).to have_received(:call).with(draft_form.id.to_s)

      allow(bulk_action("bulk_approve")).to receive(:execution_mode).and_return(:bulk)
      post :bulk_approve, params: request_params
      expect(block).to have_received(:call).with([draft_form.id.to_s])
    end
  end

  context "when signed out" do
    it "does not run the action" do
      block = spy_on_block("bulk_publish_with_banner")

      post :bulk_publish_with_banner, params: request_params

      expect(response).to have_http_status(:redirect)
      expect(block).not_to have_received(:call)
      expect(draft_form.reload).to be_draft
    end
  end
end

require "rails_helper"
require "cm_admin/testing/rspec"

# What the DemoForm custom actions do and when they are offered. How they look and open in the browser
# is covered by demo_form_actions_spec.rb.
RSpec.describe "DemoForm custom action behaviour", :cm_admin, type: :request do
  let(:user) { cm_admin_sign_in }
  let(:attributes) { {} }
  let!(:form) { FactoryBot.create(:demo_form, name: "Test Form", user:, **attributes) }

  before { user }

  context "with a draft form" do
    let(:attributes) { {status: :draft} }

    it "offers approve, not archive" do
      expect(form).to offer_action(:approve)
      expect(form).not_to offer_action(:archive)
    end

    it "approves the form (modal, patch)" do
      expect(cm_admin_run(form, :approve)).to succeed
      expect(form.reload.status).to eq("published")
    end

    it "shows the modal title from modal_configuration" do
      expect(cm_admin_open(form, :approve).title).to eq("Approve Demo Form")
    end
  end

  context "with a published form" do
    let(:attributes) { {status: :published} }

    it "offers archive, not approve" do
      expect(form).to offer_action(:archive)
      expect(form).not_to offer_action(:approve)
    end

    it "archives the form (modal, put)" do
      expect(cm_admin_run(form, :archive)).to succeed
      expect(form.reload.status).to eq("archived")
    end
  end

  context "with an inactive form" do
    let(:attributes) { {is_active: false} }

    it "offers activate" do
      expect(form).to offer_action(:activate)
    end

    it "activates the form (button, post)" do
      expect(cm_admin_run(form, :activate)).to succeed
      expect(form.reload.is_active).to be(true)
    end
  end

  context "with an active form" do
    let(:attributes) { {is_active: true} }

    it "does not offer activate" do
      expect(form).not_to offer_action(:activate)
    end

    it "offers soft delete" do
      expect(form).to offer_action(:soft_delete)
    end

    it "soft deletes the form (modal, delete)" do
      expect(cm_admin_run(form, :soft_delete)).to succeed
      expect(form.reload.is_active).to be(false)
    end
  end

  describe "toggle_favorite (button with display_if)" do
    let(:attributes) { {is_featured: false} }

    it "features the form and is then no longer offered" do
      expect(form).to offer_action(:toggle_favorite)

      expect(cm_admin_run(form, :toggle_favorite)).to succeed

      expect(form.reload.is_featured).to be(true)
      expect(form).not_to offer_action(:toggle_favorite)
    end
  end

  describe "assign_user (form_modal)" do
    let(:new_user) { FactoryBot.create(:user) }

    it "is offered and asks for the user" do
      expect(form).to offer_action(:assign_user)
      expect(cm_admin_open(form, :assign_user).field_names).to eq(%w[user_id])
    end

    it "assigns the submitted user" do
      expect(cm_admin_run(form, :assign_user, params: {user_id: new_user.id})).to succeed
      expect(form.reload.user).to eq(new_user)
    end
  end

  describe "quick_edit_page (form_modal)" do
    it "shows its form fields" do
      expect(cm_admin_open(form, :quick_edit_page).field_names).to eq(%w[name status])
    end

    it "updates the record with the submitted values" do
      expect(cm_admin_run(form, :quick_edit_page, params: {name: "Updated via Quick Edit Page", status: "published"})).to succeed
      expect(form.reload).to have_attributes(name: "Updated via Quick Edit Page", status: "published")
    end
  end
end

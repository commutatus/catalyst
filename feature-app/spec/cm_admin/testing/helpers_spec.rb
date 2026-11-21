require "rails_helper"
require "cm_admin/testing/rspec"

RSpec.describe CmAdmin::Testing::Helpers, :cm_admin, type: :request do
  describe "#cm_admin_role" do
    it "grants the listed actions with full scope and pairs create and update with new and edit" do
      role = cm_admin_role(DemoForm => %i[index new edit])

      expect(role.cm_permissions.pluck(:ar_model_name, :action_name, :scope_name)).to contain_exactly(
        %w[DemoForm index all], %w[DemoForm new all], %w[DemoForm create all],
        %w[DemoForm edit all], %w[DemoForm update all]
      )
    end

    it "grants an action within a declared policy scope" do
      role = cm_admin_role(LeaveRequest => {index: :user_only, show: :all})

      expect(role.cm_permissions.pluck(:action_name, :scope_name)).to contain_exactly(%w[index user_only], %w[show all])
    end

    it "grants every action of a model with :all" do
      role = cm_admin_role(LeaveRequest => :all)
      declared = CmAdmin::Model.find_by(name: "LeaveRequest").available_actions.map(&:name)

      expect(role.cm_permissions.pluck(:action_name)).to match_array(declared)
    end

    it "builds a role without permissions when given nothing" do
      expect(cm_admin_role.cm_permissions).to be_empty
    end

    it "accepts a model name" do
      expect(cm_admin_role("DemoForm" => %i[index]).cm_permissions.pluck(:ar_model_name)).to eq(["DemoForm"])
    end

    it "raises on an action the model does not declare, listing the declared ones" do
      expect { cm_admin_role(LeaveRequest => %i[aprove]) }.to raise_error(
        ArgumentError, /LeaveRequest has no cm_admin action :aprove\. Declared: .*:approve.*:cancel.*:index/
      )
    end

    it "raises on a policy scope the model does not declare, listing the declared ones" do
      expect { cm_admin_role(LeaveRequest => {index: :own_team}) }.to raise_error(
        ArgumentError, /LeaveRequest has no cm_admin policy scope :own_team\. Declared: :all, .*:user_only/
      )
    end

    it "raises on a class without a cm_admin block" do
      expect { cm_admin_role(CmPermission => %i[index]) }.to raise_error(ArgumentError, "CmPermission has no cm_admin block")
    end
  end

  describe "#cm_admin_path" do
    let(:demo_form) { FactoryBot.create(:demo_form) }

    it "builds collection paths" do
      expect(cm_admin_path(DemoForm, :index)).to eq("/cm_admin/demo_forms")
      expect(cm_admin_path(DemoForm, :new)).to eq("/cm_admin/demo_forms/new")
    end

    it "builds member paths from the record" do
      expect(cm_admin_path(DemoForm, :edit, demo_form)).to eq("/cm_admin/demo_forms/#{demo_form.id}/edit")
      expect(cm_admin_path(DemoForm, :approve, demo_form)).to eq("/cm_admin/demo_forms/#{demo_form.id}/approve")
    end

    it "uses the action name when the action declares no path" do
      expect(cm_admin_path(User, :dashboard_user)).to eq("/cm_admin/users/dashboard_user")
    end

    it "raises when a member action gets no record" do
      expect { cm_admin_path(DemoForm, :show) }.to raise_error(
        ArgumentError, "DemoForm action :show is a member action: pass a record"
      )
    end

    it "raises on an undeclared action" do
      expect { cm_admin_path(DemoForm, :publish, demo_form) }.to raise_error(
        ArgumentError, /DemoForm has no cm_admin action :publish\. Declared: /
      )
    end
  end

  describe "#cm_admin_sign_in" do
    let(:demo_form) { FactoryBot.create(:demo_form) }

    it "signs in a full-access user by default" do
      user = cm_admin_sign_in

      get cm_admin_path(DemoForm, :edit, demo_form)

      expect(user).to be_a(User)
      expect(response).to have_http_status(:ok)
    end

    it "signs in a new user with the given role" do
      user = cm_admin_sign_in(role: cm_admin_role(DemoForm => %i[show]))

      get cm_admin_path(DemoForm, :show, demo_form)
      expect(response).to have_http_status(:ok)

      get cm_admin_path(DemoForm, :edit, demo_form)
      expect(response).to redirect_to("/cm_admin/access-denied")
      expect(user.cm_role.cm_permissions.pluck(:action_name)).to eq(["show"])
    end

    it "signs in the given user with their own role" do
      user = FactoryBot.create(:user, cm_role: cm_admin_role)

      expect(cm_admin_sign_in(user)).to eq(user)

      get cm_admin_path(DemoForm, :index)
      expect(response).to redirect_to("/cm_admin/access-denied")
    end

    it "keeps helper requests signed in after a request that ended in an exception" do
      leave_request = FactoryBot.create(:leave_request)
      cm_admin_sign_in(role: cm_admin_role(LeaveRequest => {index: :all, show: :user_only}))

      cm_admin_request(:get, cm_admin_path(LeaveRequest, :show, leave_request))
      expect(response).to have_http_status(:not_found)

      cm_admin_request(:get, cm_admin_path(LeaveRequest, :index))
      expect(response).to have_http_status(:ok)
    end

    it "gives the given user the given role" do
      user = FactoryBot.create(:user, cm_role: cm_admin_role)
      role = cm_admin_role(DemoForm => %i[index])

      cm_admin_sign_in(user, role:)

      get cm_admin_path(DemoForm, :index)
      expect(response).to have_http_status(:ok)
      expect(user.reload.cm_role).to eq(role)
    end
  end
end

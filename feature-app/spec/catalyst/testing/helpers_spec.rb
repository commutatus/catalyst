require "rails_helper"

RSpec.describe Catalyst::Testing::Helpers, type: :request do
  describe "#catalyst_role" do
    it "grants the listed actions with full scope and pairs create and update with new and edit" do
      role = catalyst_role(DemoForm => %i[index new edit])

      expect(role.ct_permissions.pluck(:ar_model_name, :action_name, :scope_name)).to contain_exactly(
        %w[DemoForm index all], %w[DemoForm new all], %w[DemoForm create all],
        %w[DemoForm edit all], %w[DemoForm update all]
      )
    end

    it "grants an action within a declared policy scope" do
      role = catalyst_role(LeaveRequest => {index: :user_only, show: :all})

      expect(role.ct_permissions.pluck(:action_name, :scope_name)).to contain_exactly(%w[index user_only], %w[show all])
    end

    it "grants every action of a model with :all" do
      role = catalyst_role(LeaveRequest => :all)
      declared = Catalyst::Model.find_by(name: "LeaveRequest").available_actions.map(&:name)

      expect(role.ct_permissions.pluck(:action_name)).to match_array(declared)
    end

    it "builds a role without permissions when given nothing" do
      expect(catalyst_role.ct_permissions).to be_empty
    end

    it "accepts a model name" do
      expect(catalyst_role("DemoForm" => %i[index]).ct_permissions.pluck(:ar_model_name)).to eq(["DemoForm"])
    end

    it "raises on an action the model does not declare, listing the declared ones" do
      expect { catalyst_role(LeaveRequest => %i[aprove]) }.to raise_error(
        ArgumentError, /LeaveRequest has no catalyst action :aprove\. Declared: .*:approve.*:cancel.*:index/
      )
    end

    it "raises on a policy scope the model does not declare, listing the declared ones" do
      expect { catalyst_role(LeaveRequest => {index: :own_team}) }.to raise_error(
        ArgumentError, /LeaveRequest has no catalyst policy scope :own_team\. Declared: :all, .*:user_only/
      )
    end

    it "raises when the role rejects a permission" do
      allow_any_instance_of(Catalyst::Permission).to receive(:declared_scope?).and_return(false)

      expect { catalyst_role(LeaveRequest => {index: :user_only}) }
        .to raise_error(ArgumentError, "user_only is not a scope of LeaveRequest#index")
      expect { Catalyst::Testing.full_access_role }.to raise_error(ArgumentError, /all is not a scope of DemoForm#index/)
    end

    it "raises on a class without a catalyst block" do
      expect { catalyst_role(Catalyst::Permission => %i[index]) }.to raise_error(ArgumentError, "Catalyst::Permission has no catalyst block")
    end
  end

  describe "#catalyst_path" do
    let(:demo_form) { FactoryBot.create(:demo_form) }

    it "builds collection paths" do
      expect(catalyst_path(DemoForm, :index)).to eq("/catalyst/demo_forms")
      expect(catalyst_path(DemoForm, :new)).to eq("/catalyst/demo_forms/new")
    end

    it "builds member paths from the record" do
      expect(catalyst_path(DemoForm, :edit, demo_form)).to eq("/catalyst/demo_forms/#{demo_form.id}/edit")
      expect(catalyst_path(DemoForm, :approve, demo_form)).to eq("/catalyst/demo_forms/#{demo_form.id}/approve")
    end

    it "uses the action name when the action declares no path" do
      expect(catalyst_path(User, :dashboard_user)).to eq("/catalyst/users/dashboard_user")
    end

    it "raises when a member action gets no record" do
      expect { catalyst_path(DemoForm, :show) }.to raise_error(
        ArgumentError, "DemoForm action :show is a member action: pass a record"
      )
    end

    it "raises on an undeclared action" do
      expect { catalyst_path(DemoForm, :publish, demo_form) }.to raise_error(
        ArgumentError, /DemoForm has no catalyst action :publish\. Declared: /
      )
    end
  end

  describe "#catalyst_sign_in" do
    let(:demo_form) { FactoryBot.create(:demo_form) }

    it "signs in a full-access user by default" do
      user = catalyst_sign_in

      get catalyst_path(DemoForm, :edit, demo_form)

      expect(user).to be_a(User)
      expect(response).to have_http_status(:ok)
    end

    it "signs in a new user with the given role" do
      user = catalyst_sign_in(role: catalyst_role(DemoForm => %i[show]))

      get catalyst_path(DemoForm, :show, demo_form)
      expect(response).to have_http_status(:ok)

      get catalyst_path(DemoForm, :edit, demo_form)
      expect(response).to redirect_to("/catalyst/access-denied")
      expect(user.ct_role.ct_permissions.pluck(:action_name)).to eq(["show"])
    end

    it "signs in the given user with their own role" do
      user = FactoryBot.create(:user, ct_role: catalyst_role)

      expect(catalyst_sign_in(user)).to eq(user)

      get catalyst_path(DemoForm, :index)
      expect(response).to redirect_to("/catalyst/access-denied")
    end

    it "keeps helper requests signed in after a request that ended in an exception" do
      leave_request = FactoryBot.create(:leave_request)
      catalyst_sign_in(role: catalyst_role(LeaveRequest => {index: :all, show: :user_only}))

      expect { catalyst_request(:get, catalyst_path(LeaveRequest, :show, leave_request)) }.to raise_error(ActiveRecord::RecordNotFound)

      catalyst_request(:get, catalyst_path(LeaveRequest, :index))
      expect(response).to have_http_status(:ok)
    end

    it "gives the given user the given role" do
      user = FactoryBot.create(:user, ct_role: catalyst_role)
      role = catalyst_role(DemoForm => %i[index])

      catalyst_sign_in(user, role:)

      get catalyst_path(DemoForm, :index)
      expect(response).to have_http_status(:ok)
      expect(user.reload.ct_role).to eq(role)
    end
  end
end

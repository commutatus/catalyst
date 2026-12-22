require "rails_helper"

RSpec.describe Catalyst::Authorization do
  let(:role) { FactoryBot.create(:ct_role) }
  let(:user) { FactoryBot.create(:user, ct_role: role) }

  before { allow(::Current).to receive(:user).and_return(user) }

  def grant(action_name, scope_name: "all", model_name: "DemoForm")
    FactoryBot.create(:ct_permission, ct_role: role, ar_model_name: model_name, action_name:, scope_name:)
    described_class.load_permissions(user)
  end

  describe ".allowed?" do
    it "allows an action the user's role has a permission for" do
      grant("show")

      expect(described_class.allowed?("DemoForm", DemoForm, :show)).to be true
    end

    it "denies an action the role has no permission for, including the ones ApplicationPolicy used to allow" do
      grant("index")

      %i[show new create history].each do |action|
        expect(described_class.allowed?("DemoForm", DemoForm, action)).to be(false), action.to_s
      end
    end

    it "denies a permission for an action the model doesn't declare" do
      grant("not_an_action")

      expect(described_class.allowed?("DemoForm", DemoForm, :not_an_action)).to be false
    end

    it "denies a model that Catalyst doesn't manage" do
      expect(described_class.allowed?("Object", Object, :index)).to be false
    end

    it "denies a user without a role" do
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil))
      described_class.load_permissions(::Current.user)

      expect(described_class.allowed?("DemoForm", DemoForm, :index)).to be false
    end
  end

  describe ".find_permission" do
    it "finds nothing when the role's permissions are missing" do
      role = instance_double(Catalyst::Role, blank?: false, cache_key_with_version: "role-without-permissions", ct_permissions: nil)
      described_class.load_permissions(double(ct_role: role))

      expect(described_class.find_permission("DemoForm", :index)).to be_nil
    end
  end

  describe ".find_commentable!" do
    let(:parent_model) { Catalyst::Model.find_by(name: "DemoForm") }
    let(:child_class) { stub_const("ChildForm", Class.new(DemoForm)) }
    let(:child_model) { double(name: "ChildForm", ar_model: child_class) }

    it "checks the nearest registered model when several ancestors are registered" do
      stub_const("GrandchildForm", Class.new(child_class))
      allow(Catalyst.config).to receive(:catalyst_models).and_return([parent_model, child_model])
      allow(described_class).to receive(:allowed?).and_return(false)

      expect { described_class.find_commentable!("GrandchildForm", 1) }.to raise_error(Catalyst::NotAuthorizedError)
      expect(described_class).to have_received(:allowed?).with("ChildForm", child_class, "comments").once
    end

    it "denies names that are not admin models" do
      [nil, "", "Kernel", "RUBY_VERSION", "NoSuchClass", "not a class"].each do |type|
        expect { described_class.find_commentable!(type, 1) }.to raise_error(Catalyst::NotAuthorizedError)
      end
    end
  end

  describe ".authorize!" do
    let(:record) { FactoryBot.create(:demo_form) }

    it "returns the record when the role allows the action" do
      grant("show")

      expect(described_class.authorize!("DemoForm", record, :show)).to eq(record)
    end

    it "raises when the role doesn't allow the action" do
      described_class.load_permissions(user)

      expect { described_class.authorize!("DemoForm", record, :show) }.to raise_error(Catalyst::NotAuthorizedError)
    end
  end

  describe ".policy_scope" do
    before { FactoryBot.create(:demo_form) }

    it "returns every record for a permission with the full access scope" do
      grant("index")

      expect(described_class.policy_scope("DemoForm", :index)).to match_array(DemoForm.all)
    end

    it "applies the scope chosen for the permission" do
      grant("index", scope_name: "none")

      expect(described_class.policy_scope("DemoForm", :index)).to be_empty
    end

    it "limits the relation it is given" do
      grant("index")
      other = FactoryBot.create(:demo_form)

      expect(described_class.policy_scope("DemoForm", :index, DemoForm.where(id: other.id))).to eq([other])
    end

    it "returns no records without a permission" do
      described_class.load_permissions(user)

      expect(described_class.policy_scope("DemoForm", :index)).to be_empty
    end

    it "returns no records when the user has no role" do
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil))

      expect(described_class.policy_scope("DemoForm", :index)).to be_empty
    end

    it "returns no records when the user class has no ct_role" do
      allow(::Current).to receive(:user).and_return(Object.new)

      expect(described_class.policy_scope("DemoForm", :index)).to be_empty
    end
  end

  it "raises a clear error for a model that still uses override_policy" do
    expect { Catalyst::Model.new(DemoForm) { override_policy true } }
      .to raise_error(Catalyst::Error, /DemoForm: override_policy was removed/)
  end

  describe ".save_within_scope" do
    let(:scope) { DemoForm.where(id: DemoForm.where(is_active: true).select(:id)) }

    it "keeps a record created inside an IN-based scope" do
      record = FactoryBot.build(:demo_form, is_active: true)

      expect(described_class.save_within_scope(record, scope)).to be true
      expect(record).to be_persisted
    end

    it "rolls back a record created outside an IN-based scope" do
      record = FactoryBot.build(:demo_form, is_active: false)

      expect {
        expect { described_class.save_within_scope(record, scope) }.to raise_error(Catalyst::NotAuthorizedError)
      }.not_to change(DemoForm, :count)
    end

    it "rolls back a record moved outside an IN-based scope" do
      record = FactoryBot.create(:demo_form, is_active: true)
      record.is_active = false

      expect { described_class.save_within_scope(record, scope) }.to raise_error(Catalyst::NotAuthorizedError)
      expect(record.reload.is_active).to be true
    end

    it "rejects every record when the scope is empty" do
      record = FactoryBot.build(:demo_form, is_active: true)

      expect {
        expect { described_class.save_within_scope(record, DemoForm.none) }.to raise_error(Catalyst::NotAuthorizedError)
      }.not_to change(DemoForm, :count)
    end

    it "saves without a check when the scope has no conditions" do
      record = FactoryBot.build(:demo_form, is_active: false)

      expect(described_class.save_within_scope(record, DemoForm.all)).to be true
    end

    it "returns false without raising when the record is invalid" do
      record = FactoryBot.build(:demo_form, is_active: true)
      allow(record).to receive(:save).and_return(false)

      expect(described_class.save_within_scope(record, scope)).to be false
    end
  end
end

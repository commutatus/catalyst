require "rails_helper"

RSpec.describe Catalyst::Authorization do
  describe ".authorize!" do
    let(:record) { FactoryBot.create(:demo_form) }

    it "raises when the model has no policy" do
      hide_const("Catalyst::DemoFormPolicy")

      expect { described_class.authorize!("DemoForm", record, :show, missing: :deny) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "skips the check for a model without a policy by default" do
      hide_const("Catalyst::DemoFormPolicy")

      expect { described_class.authorize!("DemoForm", record, :show) }.not_to raise_error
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

      expect { described_class.find_commentable!("GrandchildForm", 1) }.to raise_error(Pundit::NotAuthorizedError)
      expect(described_class).to have_received(:allowed?).with("ChildForm", child_class, "comments").once
    end

    it "denies names that are not admin models" do
      [nil, "", "Kernel", "RUBY_VERSION", "NoSuchClass", "not a class"].each do |type|
        expect { described_class.find_commentable!(type, 1) }.to raise_error(Pundit::NotAuthorizedError)
      end
    end
  end

  describe ".policy_scope with missing: :none" do
    before do
      FactoryBot.create(:demo_form)
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user))
    end

    it "returns no records when the model has no policy scope" do
      hide_const("Catalyst::DemoFormPolicyIndexScope")

      expect(described_class.policy_scope("DemoForm", :index, missing: :none)).to be_empty
    end

    it "returns no records when the user has no role" do
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, ct_role: nil))

      expect(described_class.policy_scope("DemoForm", :index, missing: :none)).to be_empty
    end

    it "returns no records when the user class has no ct_role" do
      allow(::Current).to receive(:user).and_return(Object.new)

      expect(described_class.policy_scope("DemoForm", :index, missing: :none)).to be_empty
    end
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
        expect { described_class.save_within_scope(record, scope) }.to raise_error(Pundit::NotAuthorizedError)
      }.not_to change(DemoForm, :count)
    end

    it "rolls back a record moved outside an IN-based scope" do
      record = FactoryBot.create(:demo_form, is_active: true)
      record.is_active = false

      expect { described_class.save_within_scope(record, scope) }.to raise_error(Pundit::NotAuthorizedError)
      expect(record.reload.is_active).to be true
    end

    it "rejects every record when the scope is empty" do
      record = FactoryBot.build(:demo_form, is_active: true)

      expect {
        expect { described_class.save_within_scope(record, DemoForm.none) }.to raise_error(Pundit::NotAuthorizedError)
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

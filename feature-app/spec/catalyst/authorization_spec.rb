require "rails_helper"

RSpec.describe Catalyst::Authorization do
  describe ".authorize!" do
    let(:record) { FactoryBot.create(:demo_form) }

    it "raises by default when the model has no policy" do
      hide_const("Catalyst::DemoFormPolicy")

      expect { described_class.authorize!("DemoForm", record, :show) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "skips the check for a model without a policy when asked to" do
      hide_const("Catalyst::DemoFormPolicy")

      expect { described_class.authorize!("DemoForm", record, :show, missing: :allow) }.not_to raise_error
    end
  end

  describe "ApplicationPolicy" do
    it "denies every action and returns no records" do
      policy = ApplicationPolicy.new(FactoryBot.build(:user), DemoForm)
      FactoryBot.create(:demo_form)

      %i[index? show? create? new? update? edit? destroy? history?].each do |action|
        expect(policy.public_send(action)).to be(false), action.to_s
      end
      expect(ApplicationPolicy::Scope.new(nil, DemoForm.all).resolve).to be_empty
    end

    it "matches the copies that the gem ships" do
      copies = %w[app/policies/application_policy.rb lib/generators/catalyst/templates/application_policy.rb]
        .map { |path| Catalyst::Engine.root.join(path).read }

      expect(copies).to all(eq(Rails.root.join("app/policies/application_policy.rb").read))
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

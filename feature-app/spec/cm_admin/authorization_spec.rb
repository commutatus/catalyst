require "rails_helper"

RSpec.describe CmAdmin::Authorization do
  describe ".authorize!" do
    let(:record) { FactoryBot.create(:demo_form) }

    it "raises when the model has no policy" do
      hide_const("CmAdmin::DemoFormPolicy")

      expect { described_class.authorize!("DemoForm", record, :show, missing: :deny) }.to raise_error(Pundit::NotAuthorizedError)
    end

    it "skips the check for a model without a policy by default" do
      hide_const("CmAdmin::DemoFormPolicy")

      expect { described_class.authorize!("DemoForm", record, :show) }.not_to raise_error
    end
  end

  describe ".policy_scope with missing: :none" do
    before do
      FactoryBot.create(:demo_form)
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user))
    end

    it "returns no records when the model has no policy scope" do
      hide_const("CmAdmin::DemoFormPolicyIndexScope")

      expect(described_class.policy_scope("DemoForm", :index, missing: :none)).to be_empty
    end

    it "returns no records when the user has no role" do
      allow(::Current).to receive(:user).and_return(FactoryBot.build(:user, cm_role: nil))

      expect(described_class.policy_scope("DemoForm", :index, missing: :none)).to be_empty
    end

    it "returns no records when the user class has no cm_role" do
      allow(::Current).to receive(:user).and_return(Object.new)

      expect(described_class.policy_scope("DemoForm", :index, missing: :none)).to be_empty
    end
  end
end

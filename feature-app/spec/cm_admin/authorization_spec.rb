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

  describe ".load_permissions / .find_permission" do
    let!(:role) { CmRole.find_or_create_by(name: "Perf Spec Role") }
    let(:user) { FactoryBot.create(:user, cm_role: role) }

    before do
      CmCurrent.reset
      CmPermission.find_or_create_by(cm_role: role, ar_model_name: "DemoForm", action_name: "index")
      described_class.load_permissions(user)
    end

    it "stores permissions as a loaded array so lookups issue no queries" do
      queries = count_queries do
        5.times { described_class.find_permission("DemoForm", "index") }
      end

      expect(queries).to be_empty
      expect(described_class.find_permission("DemoForm", "index")).to be_present
    end

    it "returns nil for a missing permission" do
      expect(described_class.find_permission("DemoForm", "destroy")).to be_nil
    end
  end

  describe ".display_action?" do
    let!(:role) { CmRole.find_or_create_by(name: "Perf Display Role") }
    let(:user) { FactoryBot.create(:user, cm_role: role) }
    let(:cm_model) { CmAdmin::Model.find_by(name: "DemoForm") }
    let(:action) { CmAdmin::Models::Action.find_by(cm_model, name: "show") }
    let!(:record) { FactoryBot.create(:demo_form, user:) }

    before do
      CmCurrent.reset
      allow(::Current).to receive(:user).and_return(user)
    end

    context "when the permission scope is unconstrained" do
      before do
        CmPermission.find_or_create_by(cm_role: role, ar_model_name: "DemoForm", action_name: "show") do |permission|
          permission.scope_name = "all"
        end
        described_class.load_permissions(user)
      end

      it "returns true without issuing any queries" do
        expect(described_class.display_action?("DemoForm", action, record)).to be_truthy

        queries = count_queries do
          5.times { described_class.display_action?("DemoForm", action, record) }
        end
        expect(queries).to be_empty
      end
    end

    context "when the permission scope is constrained" do
      before do
        CmPermission.find_or_create_by(cm_role: role, ar_model_name: "DemoForm", action_name: "show") do |permission|
          permission.scope_name = "published"
        end
        allow(DemoForm).to receive(:published).and_return(DemoForm.where(status: "published"))
        described_class.load_permissions(user)
      end

      let!(:published_record) { FactoryBot.create(:demo_form, status: "published", user:) }
      let!(:draft_record) { FactoryBot.create(:demo_form, status: "draft", user:) }

      it "memoizes the scope check to one query per record" do
        queries = count_queries do
          3.times { described_class.display_action?("DemoForm", action, published_record) }
        end
        expect(queries.size).to eq(1)
      end

      it "still evaluates each record against the scope" do
        expect(described_class.display_action?("DemoForm", action, published_record)).to be_truthy
        expect(described_class.display_action?("DemoForm", action, draft_record)).to be_falsey
      end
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

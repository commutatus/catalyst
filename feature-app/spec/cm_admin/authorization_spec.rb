require "rails_helper"

RSpec.describe CmAdmin::Authorization do
  # spec/cm_admin groups have no Rails type, so CurrentAttributes are not reset between examples automatically.
  before { CmAdmin::RequestCache.clear }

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

  describe "request caching" do
    let!(:role) { CmRole.find_or_create_by(name: "Request Cache Role") }
    let(:user) { FactoryBot.create(:user, cm_role: role) }

    before do
      CmCurrent.reset
      allow(::Current).to receive(:user).and_return(user)
      CmPermission.find_or_create_by(cm_role: role, ar_model_name: "DemoForm", action_name: "index") do |permission|
        permission.scope_name = "all"
      end
      described_class.load_permissions(user)
    end

    describe ".allowed?" do
      it "builds the policy once for repeated checks" do
        allow(CmAdmin::DemoFormPolicy).to receive(:new).and_call_original

        2.times { described_class.allowed?("DemoForm", DemoForm, :index) }

        expect(CmAdmin::DemoFormPolicy).to have_received(:new).once
      end

      it "keeps answers apart per action and per record" do
        record_a, record_b = FactoryBot.create_list(:demo_form, 2, user:)
        allow(CmAdmin::DemoFormPolicy).to receive(:new).and_call_original

        expect(described_class.allowed?("DemoForm", DemoForm, :index)).to be true
        expect(described_class.allowed?("DemoForm", DemoForm, :destroy)).to be false
        described_class.allowed?("DemoForm", record_a, :index)
        described_class.allowed?("DemoForm", record_b, :index)

        expect(CmAdmin::DemoFormPolicy).to have_received(:new).exactly(4).times
      end
    end

    describe ".policy_scope" do
      it "resolves the scope once per request and spawns a fresh relation per caller" do
        allow(CmAdmin::DemoFormPolicyIndexScope).to receive(:new).and_call_original

        first = described_class.policy_scope("DemoForm", :index)
        second = described_class.policy_scope("DemoForm", :index)

        expect(CmAdmin::DemoFormPolicyIndexScope).to have_received(:new).once
        expect(second).not_to equal(first)
        expect(second.to_sql).to eq(first.to_sql)
      end

      it "does not share loaded records between callers" do
        FactoryBot.create(:demo_form)

        first = described_class.policy_scope("DemoForm", :index)
        first.to_a

        expect(described_class.policy_scope("DemoForm", :index)).not_to be_loaded
      end

      it "never caches a scope built on an explicit relation" do
        allow(CmAdmin::DemoFormPolicyIndexScope).to receive(:new).and_call_original

        described_class.policy_scope("DemoForm", :index, DemoForm.where(is_active: true))
        described_class.policy_scope("DemoForm", :index, DemoForm.where(is_active: false))

        expect(CmAdmin::DemoFormPolicyIndexScope).to have_received(:new).twice
      end
    end

    describe ".load_permissions" do
      it "clears the request cache so answers are rebuilt from the new permissions" do
        described_class.allowed?("DemoForm", DemoForm, :index)

        described_class.load_permissions(user)

        expect(CmCurrent.request_cache).to be_nil
      end

      it "runs no permission query when the permissions are already cached" do
        allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new)
        described_class.load_permissions(user)

        queries = count_queries do
          described_class.load_permissions(user)
          described_class.find_permission("DemoForm", "index")
        end

        expect(queries.map { |query| query[:sql] }.grep(/cm_permissions/)).to be_empty
      end

      it "accepts a relation cached before permissions were stored as an array" do
        allow(Rails.cache).to receive(:fetch).and_return(role.cm_permissions)

        described_class.load_permissions(user)

        expect(CmCurrent.user_permissions).to be_an(Array)
        expect(described_class.find_permission("DemoForm", "index")).to be_present
      end
    end

    describe ".display_action?" do
      let(:cm_model) { CmAdmin::Model.find_by(name: "DemoForm") }
      let(:action) { CmAdmin::Models::Action.find_by(cm_model, name: "show") }

      before do
        CmPermission.find_or_create_by(cm_role: role, ar_model_name: "DemoForm", action_name: "show") do |permission|
          permission.scope_name = "all"
        end
        described_class.load_permissions(user)
      end

      it "treats a missing record as out of scope without querying" do
        expect(count_queries { described_class.display_action?("DemoForm", action, nil) }).to be_empty
        expect(described_class.display_action?("DemoForm", action, nil)).to be false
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

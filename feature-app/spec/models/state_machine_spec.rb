require "rails_helper"

RSpec.describe Catalyst::StateMachine do
  let(:claim) { FactoryBot.create(:expense_claim) }

  describe "declaring machines" do
    it "keeps one machine per column" do
      expect(ExpenseClaim.state_machines.keys).to eq(%i[status payment_state])
    end

    it "infers states from the transitions of a string column" do
      expect(ExpenseClaim.state_machines[:status].states).to eq(%i[draft submitted approved rejected reimbursed])
    end

    it "takes the states of an enum column from the enum" do
      expect(ExpenseClaim.state_machines[:payment_state].states).to eq(%i[unpaid scheduled paid])
    end

    it "takes the admin options with the rule, one action per target state" do
      actions = ExpenseClaim.state_machines[:status].admin_actions

      expect(actions.map(&:to)).to eq(%i[submitted approved rejected draft reimbursed])
      expect(actions.find { |action| action.to == :rejected }).to have_attributes(display_name: "Reject", form_block: be_a(Proc))
    end

    it "merges a target state declared from several states into one action" do
      definition = Catalyst::StateMachine::Definition.new(ExpenseClaim, :status, initial: :draft)
      definition.transition :draft, from: :submitted, display_name: "Request changes"
      definition.transition :draft, from: :approved, icon_name: "fa-solid fa-rotate-left"

      expect(definition.admin_actions.sole.options).to eq(display_name: "Request changes", icon_name: "fa-solid fa-rotate-left")
      expect(definition.targets_from(:approved)).to eq([:draft])
    end

    it "names the actions after the column and target state unless given an action_name" do
      definition = Catalyst::StateMachine::Definition.new(ExpenseClaim, :status, initial: :draft)
      definition.transition :submitted, from: :draft
      definition.transition :accepted, from: :submitted, action_name: :status_to_approved

      submit, accept = definition.admin_actions
      expect([submit.action_name(:status), submit.bulk_action_name(:status)]).to eq(%w[status_to_submitted bulk_status_to_submitted])
      expect([accept.action_name(:status), accept.bulk_action_name(:status)]).to eq(%w[status_to_approved bulk_status_to_approved])
    end

    it "rejects options it doesn't know" do
      definition = Catalyst::StateMachine::Definition.new(ExpenseClaim, :status, initial: :draft)

      expect { definition.transition :submitted, from: :draft, label: "Submit" }
        .to raise_error(ArgumentError, /Unknown option\(s\) label/)
    end

    it "leaves background transitions and machines out of the admin" do
      definition = Catalyst::StateMachine::Definition.new(ExpenseClaim, :status, initial: :draft, background: true)
      definition.transition :submitted, from: :draft
      definition.transition :cancelled, from: :draft, background: true

      expect(definition).not_to be_admin
      expect(definition.admin_actions.map(&:to)).to eq([:submitted])
    end

    it "rejects state_machine options it doesn't know" do
      model = Class.new(ApplicationRecord) { self.table_name = "expense_claims" }

      expect { model.state_machine :status, intial: :draft }.to raise_error(ArgumentError, /unknown keyword: :intial/)
    end

    it "is available on any model without an include" do
      expect(ExpenseClaim).to include(described_class)
      expect(ExpenseClaim.ancestors).to include(described_class)
    end

    it "registers machines declared inside the catalyst block when the model calls catalyst" do
      allow(Catalyst).to receive(:defer_model_initialization)
      model = Class.new(ApplicationRecord) do
        self.table_name = "expense_claims"
        def self.name = "ExpenseClaim"

        catalyst do
          icon_name "fa-solid fa-receipt"
          state_machine(:status, initial: :draft) { transition :submitted, from: :draft }
          actions
          index { column :status }
        end
      end

      expect(model.state_machines.keys).to eq([:status])
    end

    it "registers them in tasks that skip the catalyst block" do
      allow(ApplicationRecord).to receive(:db_task_running?).and_return(true)
      allow(Catalyst).to receive(:defer_model_initialization)
      model = Class.new(ApplicationRecord) do
        self.table_name = "expense_claims"
        def self.name = "ExpenseClaim"

        catalyst { state_machine(:status, initial: :draft) { transition :submitted, from: :draft } }
      end

      expect(model.state_machines.keys).to eq([:status])
    end

    it "registers them after lines that use literal lambdas" do
      allow(ApplicationRecord).to receive(:db_task_running?).and_return(true)
      allow(Catalyst).to receive(:defer_model_initialization)
      model = Class.new(ApplicationRecord) do
        self.table_name = "expense_claims"
        def self.name = "ExpenseClaim"

        catalyst do
          # Top level on purpose: the collector must evaluate these lambdas, and it never runs an index block's body.
          column :title, display_if: lambda { |record| record.persisted? } # rubocop:disable Catalyst/BlockContext
          column :amount, display_if: proc { true } # rubocop:disable Catalyst/BlockContext
          state_machine(:status, initial: :draft) { transition :submitted, from: :draft, display_if: lambda { |claim| claim.amount.positive? } }
        end
      end

      expect(model.state_machines.keys).to eq([:status])
    end

    it "raises a broken state_machine line in tasks that skip the catalyst block" do
      allow(ApplicationRecord).to receive(:db_task_running?).and_return(true)
      allow(Catalyst).to receive(:defer_model_initialization)

      expect {
        Class.new(ApplicationRecord) do
          self.table_name = "expense_claims"
          def self.name = "ExpenseClaim"

          catalyst { state_machine(:status, intial: :draft) }
        end
      }.to raise_error(ArgumentError, /unknown keyword: :intial/)
    end

    it "still ignores other lines of the catalyst block that fail without the DSL" do
      allow(ApplicationRecord).to receive(:db_task_running?).and_return(true)
      allow(Catalyst).to receive(:defer_model_initialization)
      model = Class.new(ApplicationRecord) do
        self.table_name = "expense_claims"
        def self.name = "ExpenseClaim"

        catalyst do
          state_machine(:status, initial: :draft) { transition :submitted, from: :draft }
          actions
          index { column :status }.fetch(:missing)
        end
      end

      expect(model.state_machines.keys).to eq([:status])
    end

    it "rejects states whose predicate the model already has" do
      model = Class.new(ApplicationRecord) do
        self.table_name = "expense_claims"
        def self.name = "ExpenseClaim"
      end

      expect { model.state_machine(:status, initial: :draft) { transition :valid, from: :draft } }
        .to raise_error(ArgumentError, /valid on ExpenseClaim.status would clash with existing method valid\?/)
    end

    it "steps aside for another gem's state_machine, whichever loaded first" do
      Object.singleton_class.define_method(:state_machine) { |*| :other_gem }
      model = Class.new(ApplicationRecord) { self.table_name = "expense_claims" }

      expect(model.state_machine(:status)).to eq(:other_gem)
      expect(model).not_to include(described_class)
    ensure
      Object.singleton_class.remove_method(:state_machine)
    end

    it "ignores machines another library wrote into the state_machines accessor" do
      model = Class.new(ExpenseClaim) do
        def self.name = "ExpenseClaim"
        def self.state_machines = super.merge(payment_state: Object.new)
      end

      expect(model.state_machine_definitions).to all(be_a(described_class::Definition))
      expect(model.find(claim.id).allowed_transitions).to eq(%i[submitted])
    end

    it "works when declared before the column's enum" do
      expect(claim).to be_unpaid
      expect(claim).to respond_to(:draft?, :unpaid?)
      expect(claim).not_to respond_to(:archived?)
    end

    it "defines predicates for string-column states" do
      expect(claim).to be_draft
      expect(claim).not_to be_submitted
    end
  end

  describe "initial state" do
    it "starts new records in the initial state of each machine" do
      expect(claim.status).to eq("draft")
      expect(claim.payment_state).to eq("unpaid")
    end

    it "keeps a state given on create" do
      expect(FactoryBot.create(:expense_claim, :approved).status).to eq("approved")
    end
  end

  describe "#transition_to!" do
    it "moves along an allowed transition" do
      claim.transition_to!(:submitted)

      expect(claim.reload).to be_submitted
    end

    it "saves the given attributes with the new state" do
      claim.transition_to!(:submitted)
      claim.transition_to!(:rejected, rejection_comment: "Missing receipt")

      expect(claim.reload.rejection_comment).to eq("Missing receipt")
    end

    it "raises and leaves the record unchanged when the move isn't allowed" do
      expect { claim.transition_to!(:approved) }
        .to raise_error(ActiveRecord::RecordInvalid, /Status can't change from draft to approved/)
      expect(claim.status).to eq("draft")
      expect(claim.reload.status).to eq("draft")
    end

    context "with before_transition callbacks" do
      let(:model) do
        Class.new(ExpenseClaim) do
          def self.name = "ExpenseClaim"

          cattr_accessor :calls, default: []

          state_machine :status, initial: :draft do
            transition :submitted, from: :draft, guard: ->(claim) { claim.amount < 1000 }
            transition :approved, from: :submitted
            transition :rejected, from: :submitted
            before_transition { |from, to| calls << [from, to] }
          end
        end
      end
      let(:record) { model.find(claim.id) }

      it "doesn't run them for a move the rules refuse" do
        expect { record.transition_to!(:approved) }.to raise_error(ActiveRecord::RecordInvalid, /can't change from draft to approved/)
        expect(model.calls).to be_empty
      end

      it "doesn't run them for a move a guard refuses" do
        record.update_columns(amount: 5000)

        expect { record.transition_to!(:submitted) }.to raise_error(ActiveRecord::RecordInvalid, /under the current conditions/)
        expect(model.calls).to be_empty
      end
    end

    it "rolls the state back when the record fails validation" do
      claim.transition_to!(:submitted)

      expect(claim.transition_to(:rejected)).to be(false)
      expect(claim.errors[:rejection_comment]).to be_present
      expect(claim.status).to eq("submitted")
    end

    context "with a store_accessor attribute" do
      let(:model) do
        Class.new(ExpenseClaim) do
          def self.name = "ExpenseClaim"

          store :revision_comment, accessors: %i[reviewer_note], coder: JSON
        end
      end
      let(:record) { model.find(claim.id) }

      it "saves it with the new state" do
        record.transition_to!(:submitted, reviewer_note: "Receipt attached")

        expect(model.find(claim.id)).to have_attributes(status: "submitted", reviewer_note: "Receipt attached")
      end

      it "puts it back when the transition fails" do
        record.transition_to!(:submitted)

        expect(record.transition_to(:rejected, reviewer_note: "Missing receipt")).to be(false)
        expect(record).to have_attributes(status: "submitted", reviewer_note: nil)
        expect(record).not_to be_changed
      end
    end

    context "when an after_transition callback raises" do
      let(:model) do
        Class.new(ExpenseClaim) do
          def self.name = "ExpenseClaim"

          state_machine :status, initial: :draft do
            transition :submitted, from: :draft
            transition :rejected, from: :submitted
            after_transition(to: :submitted) { raise "Mailer down" }
          end
        end
      end
      let(:record) { model.find(claim.id) }

      it "puts the record back to the state in the database" do
        expect { record.transition_to!(:submitted) }.to raise_error("Mailer down")

        expect(record).to have_attributes(status: "draft", submitted_at: nil)
        expect(record).not_to be_changed
        expect(model.find(claim.id).status).to eq("draft")
      end

      it "keeps edits made before the call unsaved" do
        record.title = "Airport taxi"

        expect { record.transition_to!(:submitted) }.to raise_error("Mailer down")

        expect(record).to have_attributes(status: "draft", title: "Airport taxi", changed: ["title"])
        expect(model.find(claim.id).title).not_to eq("Airport taxi")
      end
    end

    it "moves from the saved state when the column has an unsaved change" do
      model = Class.new(ExpenseClaim) do
        def self.name = "ExpenseClaim"

        cattr_accessor :moves, default: []

        state_machine :status, initial: :draft do
          transition :submitted, from: :draft
          transition :approved, from: :submitted
          transition :rejected, from: :submitted
          after_transition { |from, to| moves << [from, to] }
        end
      end
      record = model.find(claim.id)
      record.status = "approved"

      expect(record.allowed_transitions).to eq([:submitted])
      record.transition_to!(:submitted)

      expect(model.moves).to eq([%i[draft submitted]])
    end

    context "with is_required form fields on the transition" do
      let(:model) do
        Class.new(ExpenseClaim) do
          def self.name = "ExpenseClaim"

          cattr_accessor :calls, default: []

          state_machine :status, initial: :draft do
            transition :submitted, from: :draft do
              form_field :submitted_at, input_type: :date, is_required: true
              form_field :revision_comment, input_type: :text
            end
            transition :rejected, from: :submitted
            before_transition { |from, to| calls << [from, to] }
          end
        end
      end
      let(:record) { model.find(claim.id) }

      it "refuses the move when a required field is blank, before any callback" do
        expect { record.transition_to!(:submitted) }.to raise_error(ActiveRecord::RecordInvalid, /Submitted at can't be blank/)
        expect(record.reload).to be_draft
        expect(model.calls).to be_empty
      end

      it "makes the move when the required field is given" do
        record.transition_to!(:submitted, submitted_at: "2026-12-08")

        expect(record.reload).to have_attributes(status: "submitted", submitted_at: Time.zone.parse("2026-12-08"))
      end

      it "applies to plain updates too" do
        expect(record.update(status: "submitted")).to be(false)
        expect(record.errors.full_messages).to eq(["Submitted at can't be blank"])
      end

      it "doesn't require fields that aren't marked is_required" do
        record.transition_to!(:submitted, submitted_at: Time.current)

        expect(record.reload).to have_attributes(status: "submitted", revision_comment: nil)
      end

      it "skips a required field the record can't read" do
        model = Class.new(ExpenseClaim) do
          def self.name = "ExpenseClaim"

          state_machine :status, initial: :draft do
            transition :submitted, from: :draft do
              form_field :approval_token, is_required: true
            end
            transition :rejected, from: :submitted
          end
        end
        record = model.find(claim.id)

        expect { record.transition_to!(:submitted) }.not_to raise_error
        expect(record.reload).to be_submitted
      end
    end

    it "reports a required field the model also validates only once" do
      claim.transition_to!(:submitted)

      expect(claim.update(status: "rejected")).to be(false)
      expect(claim.errors.full_messages).to eq(["Rejection comment can't be blank"])
    end

    it "runs each machine on its own column" do
      approved = FactoryBot.create(:expense_claim, :approved)

      approved.transition_to!(:scheduled, on: :payment_state)

      expect(approved.reload).to have_attributes(status: "approved", payment_state: "scheduled")
    end
  end

  describe "the transition rules" do
    it "apply to plain updates too" do
      expect(claim.update(status: "reimbursed")).to be(false)
      expect(claim.errors[:status]).to include("can't change from draft to reimbursed")
    end

    it "reject states the machine doesn't know" do
      expect(claim.update(status: "archived")).to be(false)
      expect(claim.errors[:status]).to be_present
    end

    it "apply to enum columns" do
      expect(claim.update(payment_state: :paid)).to be(false)
      expect(claim.errors[:payment_state]).to include("can't change from unpaid to paid")
    end
  end

  describe "#state_machine" do
    it "lists the moves allowed from the current state" do
      claim.transition_to!(:submitted)

      expect(claim.allowed_transitions).to eq(%i[approved rejected draft])
      expect(claim.can_transition_to?(:approved)).to be(true)
      expect(claim.can_transition_to?(:paid, on: :payment_state)).to be(false)
    end
  end

  describe "guards" do
    let(:model) do
      Class.new(ExpenseClaim) do
        def self.name = "ExpenseClaim"

        state_machine :status, initial: :draft do
          transition :approved, from: :submitted, guard: :under_approval_cap?
          transition :rejected, from: :submitted, guard: ->(claim) { claim.amount < 10_000 }
        end

        def under_approval_cap? = amount <= 50_000
      end
    end
    let(:record) { model.find(claim.id) }

    it "accepts a method name or a lambda and rejects other values" do
      definition = Catalyst::StateMachine::Definition.new(ExpenseClaim, :status, initial: :draft)
      definition.transition :approved, from: :submitted, guard: :under_approval_cap?
      definition.transition :rejected, from: :submitted, guard: ->(_claim) { true }

      expect { definition.transition :reimbursed, from: :approved, guard: "under_approval_cap" }
        .to raise_error(ArgumentError, /guard .* must be a method name or a lambda/)
    end

    it "allows the move only while the guard passes" do
      record.update_columns(status: "submitted", amount: 40_000)

      expect(record.can_transition_to?(:approved)).to be(true)
      record.transition_to!(:approved)

      expect(record.reload).to be_approved
    end

    it "blocks transition_to! and direct updates while the guard fails" do
      record.update_columns(status: "submitted", amount: 60_000)

      expect(record.can_transition_to?(:approved)).to be(false)
      expect { record.transition_to!(:approved) }
        .to raise_error(ActiveRecord::RecordInvalid, /Status can't change to approved under the current conditions/)
      expect(record.reload).to be_submitted

      record.update(status: "approved")
      expect(record.errors[:status]).to include("can't change to approved under the current conditions")
      expect(record.reload).to be_submitted
    end

    it "evaluates a lambda guard with the record" do
      record.update_columns(status: "submitted", amount: 20_000)

      expect(record.can_transition_to?(:rejected)).to be(false)

      record.update_columns(amount: 5_000)
      expect(record.can_transition_to?(:rejected)).to be(true)
    end

    it "applies a guard per source state, for a two-step approval" do
      model = Class.new(ExpenseClaim) do
        def self.name = "ExpenseClaim"

        state_machine :status, initial: :draft do
          transition :pending_approval, from: :submitted, guard: ->(claim) { claim.amount > 50_000 }
          transition :approved, from: :pending_approval
          transition :approved, from: :submitted, guard: ->(claim) { claim.amount <= 50_000 }
          transition :rejected, from: :submitted
        end
      end
      record = model.find(claim.id)

      record.update_columns(status: "submitted", amount: 60_000)
      expect(record.can_transition_to?(:approved)).to be(false)
      expect(record.can_transition_to?(:pending_approval)).to be(true)
      record.transition_to!(:pending_approval)

      expect(record.can_transition_to?(:approved)).to be(true)
      record.transition_to!(:approved)

      expect(record.reload).to be_approved
    end
  end

  describe "after_commit callbacks" do
    let(:model) do
      Class.new(ExpenseClaim) do
        def self.name = "ExpenseClaim"

        cattr_accessor :committed, default: []

        state_machine :status, initial: :draft do
          transition :submitted, from: :draft
          transition :rejected, from: :submitted
          after_transition(to: :submitted, after_commit: true) { committed << id }
        end
      end
    end

    it "runs once the transaction commits" do
      record = model.create!(title: "Taxi", amount: 10)

      record.transition_to!(:submitted)

      expect(model.committed).to eq([record.id])
    end

    it "doesn't run when the transaction rolls back" do
      record = model.create!(title: "Taxi", amount: 10)

      ActiveRecord::Base.transaction do
        record.transition_to!(:submitted)
        raise ActiveRecord::Rollback
      end

      expect(model.committed).to be_empty
    end
  end

  describe "transition log" do
    include ActiveSupport::Testing::TimeHelpers

    let(:user) { FactoryBot.create(:user) }

    before { Current.user = user }
    after { Current.reset }

    it "records every move, the creation included, with who made it" do
      claim.transition_to!(:submitted)
      claim.transition_to!(:draft, revision_comment: "Add the receipt")
      claim.transition_to!(:submitted)
      claim.transition_to!(:rejected, rejection_comment: "Missing receipt")

      rows = claim.state_transitions.on_column(:status).chronological
      expect(rows.map { |row| [row.from_state, row.to_state] })
        .to eq([[nil, "draft"], %w[draft submitted], %w[submitted draft], %w[draft submitted], %w[submitted rejected]])
      expect(rows.map(&:transitioned_by).uniq).to eq([user])
    end

    it "keeps the values passed with the move, leaving out blank ones" do
      claim.transition_to!(:submitted)
      claim.transition_to!(:rejected, rejection_comment: "Missing receipt", revision_comment: "")

      expect(claim.state_transitions.chronological.last.metadata).to eq("rejection_comment" => "Missing receipt")
    end

    it "logs a plain update of the column, and each machine on its own" do
      claim = FactoryBot.create(:expense_claim, :submitted)

      claim.update!(status: "approved", payment_state: "scheduled")

      expect(claim.state_transitions.where.not(from_state: nil).pluck(:state_column, :from_state, :to_state, :metadata))
        .to contain_exactly(["status", "submitted", "approved", {}], ["payment_state", "unpaid", "scheduled", {}])
    end

    it "adds nothing when a save leaves the state alone" do
      claim

      expect { claim.update!(title: "Airport taxi") }.not_to change(Catalyst::StateTransition, :count)
    end

    it "adds nothing for a move that rolls back" do
      claim
      model = Class.new(ExpenseClaim) do
        def self.name = "ExpenseClaim"

        state_machine :status, initial: :draft do
          transition :submitted, from: :draft
          transition :rejected, from: :submitted
          after_transition(to: :submitted) { raise "Mailer down" }
        end
      end

      expect { model.find(claim.id).transition_to!(:submitted) }.to raise_error("Mailer down")
      expect(claim.state_transitions.where(to_state: "submitted")).to be_empty
    end

    it "answers when and by whom a state was last entered" do
      claim.transition_to!(:submitted)
      claim.transition_to!(:draft, revision_comment: "Add the receipt")
      travel 1.hour
      claim.transition_to!(:submitted)

      expect(claim.transitioned_at(:submitted)).to be_within(1.second).of(Time.current)
      expect(claim.transitioned_by(:submitted)).to eq(user)
      expect(claim.transitioned_at(:approved)).to be_nil
    end

    it "leaves the user out when there is none" do
      Current.reset

      claim.transition_to!(:submitted)

      expect(claim.state_transitions.chronological.last.transitioned_by).to be_nil
    end

    it "logs nothing until the table exists" do
      allow(Catalyst::StateTransition).to receive(:table_exists?).and_return(false)

      expect { claim.transition_to!(:submitted) }.not_to change { Catalyst::StateTransition.unscoped.count }
      expect(claim.transitioned_at(:submitted)).to be_nil
    end
  end
end

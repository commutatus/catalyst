require "rails_helper"

RSpec.describe "ExpenseClaim state machine actions", type: :request do
  let(:user) { catalyst_sign_in }
  let!(:claim) { FactoryBot.create(:expense_claim, user:) }

  describe "the generated actions" do
    it "adds an action per transition and a bulk action where allow_bulk is set" do
      names = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions.map(&:name)

      expect(names).to include("status_to_submitted", "status_to_rejected", "payment_state_to_paid",
        "bulk_status_to_submitted", "bulk_status_to_approved")
      expect(names).not_to include("bulk_status_to_rejected")
    end

    it "groups a machine's transitions under one dropdown, each labelled with just its name" do
      actions = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions

      expect(actions.find { |entry| entry.name == "status_to_submitted" })
        .to have_attributes(display_name: "Submit", group_name: "Transition: Status")
      expect(actions.find { |entry| entry.name == "payment_state_to_paid" }).to have_attributes(group_name: "Transition: Payment state")
      expect(actions.find { |entry| entry.name == "bulk_status_to_submitted" })
        .to have_attributes(display_name: "Bulk Transition: Submit", group_name: nil)
    end

    it "leaves the only transition of a machine ungrouped" do
      definition = Catalyst::StateMachine::Definition.new(ExpenseClaim, :status, initial: :draft)
      definition.transition :submitted, from: :draft
      ct_model = Catalyst::Model.find_by(name: "ExpenseClaim")

      expect(ct_model.send(:transition_group, definition) { :ungrouped }).to eq(:ungrouped)
    end

    it "describes a move without a form by its target" do
      user
      claim.update_columns(status: "submitted")

      expect(catalyst_open(claim, :status_to_approved).text).to include("You're moving this expense claim to Approved.")
    end

    it "describes a bulk move by its target only" do
      action = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions.find { |entry| entry.name == "bulk_status_to_submitted" }

      expect(action.modal_configuration[:description]).to eq("You're moving the selected expense claims to Submitted.")
    end

    it "gives a transition with a form no default description" do
      action = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions.find { |entry| entry.name == "status_to_rejected" }

      expect(action.modal_configuration).not_to have_key(:description)
    end

    it "offers only the moves allowed from the record's state" do
      user
      expect(catalyst_offered_actions(claim)).to include("status_to_submitted")
      expect(catalyst_offered_actions(claim)).not_to include("status_to_approved", "payment_state_to_scheduled")

      claim.transition_to!(:submitted)

      expect(catalyst_offered_actions(claim)).to include("status_to_approved", "status_to_rejected", "status_to_draft")
      expect(catalyst_offered_actions(claim)).not_to include("status_to_submitted")
    end

    it "respects the transition's display_if" do
      user
      approved = FactoryBot.create(:expense_claim, :approved, user:)
      rejected = FactoryBot.create(:expense_claim, status: :rejected, rejection_comment: "No", user:)

      expect(catalyst_offered_actions(approved)).to include("payment_state_to_scheduled")
      expect(catalyst_offered_actions(rejected)).not_to include("payment_state_to_scheduled")
    end
  end

  describe "running a transition" do
    before { user }

    it "transitions directly when there is no method:" do
      claim.update_columns(status: "submitted")

      expect(catalyst_run(claim, :status_to_approved)).to succeed
      expect(claim.reload).to be_approved
    end

    it "calls a method that takes no arguments" do
      expect(catalyst_run(claim, :status_to_submitted)).to succeed
      expect(claim.reload).to be_submitted
    end

    it "passes form values as keywords" do
      claim.transition_to!(:submitted)

      expect(catalyst_run(claim, :status_to_rejected, params: {rejection_comment: "No receipt"})).to succeed
      expect(claim.reload).to have_attributes(status: "rejected", rejection_comment: "No receipt")
    end

    it "passes the fields of a dynamic section that display_if hides, as it does for static fields" do
      section = Catalyst::Model.find_by(name: "ExpenseClaim").available_fields[:status_to_draft].first.rows.first.sections.first
      original = section.display_if
      section.display_if = ->(_record) { false }
      claim.transition_to!(:submitted)

      expect(catalyst_run(claim, :status_to_draft, params: {revision_comment: "Add the receipt"})).to succeed
      expect(claim.reload).to have_attributes(status: "draft", revision_comment: "Add the receipt")
    ensure
      section.display_if = original
    end

    it "passes form values declared in a dynamic section" do
      claim.transition_to!(:submitted)

      expect(catalyst_run(claim, :status_to_draft, params: {revision_comment: "Add the receipt"})).to succeed
      expect(claim.reload).to have_attributes(status: "draft", revision_comment: "Add the receipt")
    end

    it "refuses a method that takes form values positionally when the action is built" do
      ct_model = Catalyst::Model.find_by(name: "ExpenseClaim")
      transition = ExpenseClaim.state_machines[:status].admin_actions.find { |action| action.to == :rejected }
      positional = Class.new { def reject(rejection_comment) = rejection_comment }.instance_method(:reject)
      allow(ExpenseClaim).to receive(:instance_method).and_call_original
      allow(ExpenseClaim).to receive(:instance_method).with(:reject).and_return(positional)

      expect { ct_model.send(:check_transition_method!, transition) }
        .to raise_error(ArgumentError, 'ExpenseClaim#reject must take the form fields of the "Reject" transition as keyword arguments')
    end

    it "fails with the record's errors when the form value is missing" do
      claim.transition_to!(:submitted)

      expect(catalyst_run(claim, :status_to_rejected)).to fail_with("Rejection comment can't be blank")
      expect(claim.reload).to be_submitted
    end

    it "passes the record and its errors to the transition's default error_message" do
      claim.transition_to!(:submitted)
      action = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions.find { |entry| entry.name == "status_to_rejected" }
      allow(action.error_message).to receive(:call).and_call_original

      expect(catalyst_run(claim, :status_to_rejected)).to fail_with("Rejection comment can't be blank")
      expect(action.error_message).to have_received(:call)
        .with(claim, having_attributes(full_messages: ["Rejection comment can't be blank"]))
    end

    it "builds a default error message naming the model and the target state" do
      claim.transition_to!(:submitted)
      action = Catalyst::Model.find_by(name: "ExpenseClaim").available_actions.find { |entry| entry.name == "status_to_rejected" }
      errors = instance_double(ActiveModel::Errors, full_messages: ["Rejection comment can't be blank"])

      expect(action.error_message.call(claim, errors)).to eq(
        header: "Expense claim couldn't be moved to rejected", body: "Rejection comment can&#39;t be blank"
      )
    end

    it "fails when the record can't make the move" do
      expect(catalyst_run(claim, :status_to_reimbursed)).to fail_with("Status can't change from draft to reimbursed")
      expect(claim.reload).to be_draft
    end
  end

  describe "bulk transitions" do
    before { user }

    it "moves every record that can make the move and reports the rest" do
      other = FactoryBot.create(:expense_claim, user:)
      submitted = FactoryBot.create(:expense_claim, :submitted, user:)

      result = catalyst_run_bulk(ExpenseClaim, :bulk_status_to_submitted, [claim, other, submitted])

      expect(result).to fail_for(submitted).with_message("Status can't change from submitted to submitted")
      expect([claim.reload, other.reload]).to all(be_submitted)
    end
  end

  describe "the index" do
    before { user }

    it "filters by state without a declared filter" do
      submitted = FactoryBot.create(:expense_claim, :submitted, user:)

      index = catalyst_index(ExpenseClaim, filters: {status: ["submitted"]})

      expect(index).to include_records(submitted)
      expect(index).not_to list_records(claim)
    end

    it "offers the machine's states as filter options for a string column" do
      helper = Object.new.extend(Catalyst::ViewHelpers::FilterHelper)
      helper.instance_variable_set(:@model, Catalyst::Model.find_by(name: "ExpenseClaim"))
      filter = helper.instance_variable_get(:@model).find_filter(:status)

      options = helper.filter_options_for(filter).map(&:last)

      expect(options).to include("draft", "submitted", "approved", "rejected", "reimbursed")
    end
  end
end

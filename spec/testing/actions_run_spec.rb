require "rails_helper"
require_relative "../support/sandboxed_example_groups"

RSpec.describe "catalyst actions run", type: :request do
  include SandboxedExampleGroups

  let(:ct_model) { Catalyst::Testing::Dsl.model(DemoForm) }

  def press(*names, model: ct_model)
    others = model.available_actions.map { |action| "#{model.name}##{action.name}" } - names.map { |name| "#{model.name}##{name}" }
    sandboxed_results(type: :request) { it_behaves_like "catalyst actions run", models: [model], skip: others }.values
  end

  def replace_block(name, &block)
    allow(ct_model.find_action(name)).to receive(:code_block).and_return(block)
  end

  it "passes an action that works, with or without a form" do
    expect(press("styled_action", "quick_edit", "bulk_status_update").map(&:status)).to eq(%i[passed passed passed])
  end

  it "fails an action whose code is broken, though the user only sees an error alert" do
    replace_block("styled_action") { nil }
    result = press("styled_action").sole

    expect(result.status).to eq(:failed)
    expect(result.exception.message).to include("DemoForm#styled_action crashed with NoMethodError")
  end

  it "fails a bulk action whose code is broken" do
    replace_block("bulk_approve") { |id| DemoForm.where(no_such_column: id).load }

    expect(press("bulk_approve").sole.exception.message).to include("ActiveRecord::StatementInvalid")
  end

  it "fails an action that has nowhere to go afterwards" do
    replace_block("export_all") { DemoForm.new }

    expect(press("export_all").sole.exception.message).to include("ActionController::UrlGenerationError")
  end

  it "passes an action that refuses the record" do
    replace_block("styled_action") { raise "Only published forms can be styled" }

    expect(press("styled_action").sole.status).to eq(:passed)
  end

  it "finds a record in the state an action needs" do
    allow(ct_model.find_action("styled_action")).to receive(:display_if).and_return(lambda(&:archived?))

    expect(press("styled_action").sole.status).to eq(:passed)
  end

  it "presses every move of a state_machine, also when it depends on another one" do
    claims = Catalyst::Testing::Dsl.model(ExpenseClaim)
    moves = claims.available_actions.map(&:name).grep(/_to_/)

    expect(moves).to include("status_to_reimbursed", "payment_state_to_paid")
    expect(press(*moves, model: claims).map(&:status).uniq).to eq([:passed])
  end

  it "finds a record owned by the signed-in user" do
    allow(ct_model.find_action("styled_action")).to receive(:display_if).and_return(->(form) { form.user_id == Current.user&.id })

    expect(press("styled_action").sole.status).to eq(:passed)
  end

  it "fails when display_if itself is broken" do
    allow(ct_model.find_action("styled_action")).to receive(:display_if).and_return(lambda(&:no_such_method))

    expect(press("styled_action").sole.exception).to be_a(NoMethodError)
  end

  it "lists an action that is never offered as pending" do
    allow(ct_model.find_action("styled_action")).to receive(:display_if).and_return(->(_form) { false })
    result = press("styled_action").sole

    expect(result.status).to eq(:pending)
    expect(result.pending_message).to start_with("not offered for any record")
  end

  it "lists an action that needs a file as pending" do
    expect(press("bulk_upload_media").sole.pending_message).to start_with("nothing to fill in for demo_form[attachments][]")
  end

  it "blocks a call to another machine and lists the action as pending" do
    replace_block("styled_action") { Net::HTTP.get(URI("http://payments.example.com/pay")) }
    result = press("styled_action").sole

    expect(result.status).to eq(:pending)
    expect(result.pending_message).to start_with("calls payments.example.com")
  end
end

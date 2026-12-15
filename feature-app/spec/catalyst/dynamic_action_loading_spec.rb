require "rails_helper"

RSpec.describe Catalyst::DemoFormController, "on-demand action loading", type: :controller do
  include Devise::Test::ControllerHelpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
  let(:model_action_names) { ct_model.available_actions.map(&:name) }

  before { sign_in user }

  it "does not define a method per model action on the generated controller" do
    defined_methods = described_class.instance_methods(false).map(&:to_s) + described_class.private_instance_methods(false).map(&:to_s)

    expect(model_action_names).to include("index", "show", "new", "edit")
    expect(defined_methods & model_action_names).to be_empty
  end

  it "resolves every model action when it is requested" do
    model_action_names.each do |name|
      expect(controller.available_action?(name)).to eq("run_model_action"), "expected #{name} to be resolved from the model"
    end
  end

  it "keeps rejecting names that are neither model actions nor controller actions" do
    expect(controller.available_action?("not_a_model_action")).to be_nil
    expect { get :not_a_model_action, params: {use_route: "catalyst/demo_forms"} }.to raise_error(AbstractController::ActionNotFound)
  end

  it "picks up an action added to the model after its controller was built" do
    late_action = Catalyst::Models::Action.new(name: "late_probe", verb: :get, path: "late_probe", model_name: "DemoForm")
    ct_model.available_actions << late_action

    expect(controller.available_action?("late_probe")).to eq("run_model_action")
  ensure
    ct_model.available_actions.delete(late_action)
  end

  it "dispatches a requested action to its handler with the model context set" do
    allow(ct_model).to receive(:current_action=).and_call_original

    get :index, params: {use_route: "catalyst/demo_forms"}

    expect(response).to have_http_status(:ok)
    expect(assigns(:model)).to eq(ct_model)
    expect(assigns(:action).name).to eq("index")
    expect(ct_model).to have_received(:current_action=).with(have_attributes(name: "index")).at_least(:once)
  end

  it "still routes non-model controller actions" do
    expect(controller.available_action?("row_actions")).to eq("row_actions")
    expect(controller.available_action?("fetch_drawer")).to eq("fetch_drawer")
  end
end

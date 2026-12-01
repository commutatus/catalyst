require "rails_helper"

RSpec.describe Catalyst::Model, "request-scoped state" do
  let(:ct_model) { described_class.find_by(name: "DemoForm") }
  let(:other_model) { described_class.find_by(name: "BlogPost") }
  let(:index_action) { Catalyst::Models::Action.find_by(ct_model, name: "index") }
  let(:show_action) { Catalyst::Models::Action.find_by(ct_model, name: "show") }

  after { Catalyst::Current.reset }

  it "keeps params and current_action separate per thread on the same model" do
    first_set = Queue.new
    second_set = Queue.new

    first = Thread.new do
      ct_model.params = {id: "1"}
      ct_model.current_action = index_action
      first_set << true
      second_set.pop
      [ct_model.params, ct_model.current_action]
    end
    second = Thread.new do
      first_set.pop
      ct_model.params = {id: "2"}
      ct_model.current_action = show_action
      second_set << true
      [ct_model.params, ct_model.current_action]
    end

    expect(first.value).to eq([{id: "1"}, index_action])
    expect(second.value).to eq([{id: "2"}, show_action])
  end

  it "keeps values separate per model within a request" do
    ct_model.params = {id: "1"}

    expect(other_model.params).to be_nil
  end

  it "clears values when the request state is reset" do
    ct_model.params = {id: "1"}
    ct_model.current_action = index_action

    Catalyst::Current.reset

    expect(ct_model.params).to be_nil
    expect(ct_model.current_action).to be_nil
  end

  it "lets action code blocks read the params of the current request" do
    action = ct_model.available_actions.find { |a| a.is_a?(Catalyst::Models::CustomAction) && a.code_block }
    reader = ct_model.instance_exec { -> { params } }

    ct_model.params = {id: "42"}

    expect(action.parent).to be_present
    expect(reader.call).to eq({id: "42"})
  end
end

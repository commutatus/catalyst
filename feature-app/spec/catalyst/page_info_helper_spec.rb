require "rails_helper"

RSpec.describe Catalyst::ViewHelpers::PageInfoHelper do
  let(:show_action) { Catalyst::Models::Action.new(name: "show") }
  let(:dashboard_action) do
    Catalyst::Models::Action.new(
      name: "dashboard",
      action_type: :dashboard,
      page_title: "Dashboard Title"
    )
  end
  let(:model) { Struct.new(:available_actions).new([show_action]) }
  let(:view) do
    Object.new.extend(Catalyst::ViewHelpers).tap do |helper|
      helper.instance_variable_set(:@model, model)
      helper.instance_variable_set(:@action, dashboard_action)
      helper.instance_variable_set(:@current_action, dashboard_action)
      helper.instance_variable_set(:@ar_object, [])
      helper.define_singleton_method(:action_name) { "dashboard" }
      helper.define_singleton_method(:display_name) { |_record| "Model" }
    end
  end

  it "uses the configured dashboard title when there are no records" do
    expect(view.action_title).to eq("Dashboard Title")
  end
end

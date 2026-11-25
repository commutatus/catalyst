require "rails_helper"
require_relative "../../support/sandboxed_example_groups"

RSpec.describe Catalyst::Testing::Smoke do
  def pages(model_name)
    described_class.pages_for(Catalyst::Model.find_by(name: model_name))
  end

  def page(model_name, id)
    pages(model_name).find { |candidate| candidate.id == id } || raise("no page #{id}: #{pages(model_name).map(&:id)}")
  end

  let(:demo_form) { FactoryBot.create(:demo_form) }

  it "lists the default pages and tabs" do
    expect(pages("DemoForm").map(&:id)).to include(
      "DemoForm#index", "DemoForm#new", "DemoForm#show", "DemoForm#edit", "DemoForm#history", "DemoForm#constant_maps"
    )
  end

  it "leaves out actions that change data" do
    expect(pages("DemoForm").map(&:id)).not_to include(
      "DemoForm#create", "DemoForm#update", "DemoForm#destroy", "DemoForm#quick_edit_page_update"
    )
  end

  it "lists custom page and form_page actions" do
    expect(page("DemoForm", "DemoForm#detailed_view_page").path(demo_form))
      .to eq("/cm_admin/demo_forms/#{demo_form.id}/detailed_view_page")
    expect(page("DemoForm", "DemoForm#quick_edit_page")).to be_needs_record
  end

  it "opens modal and form_modal actions through the modal endpoint" do
    approve = page("DemoForm", "DemoForm#approve")

    expect(approve).to be_needs_record.and be_turbo_stream
    expect(approve.path(demo_form)).to eq("/cm_admin/demo_forms/#{demo_form.id}/custom_action_modal/approve")
    expect(page("DemoForm", "DemoForm#assign_user").kind).to eq(:modal)
  end

  it "lists each dashboard and each of its widgets" do
    ids = pages("User").map(&:id)
    widget = pages("User").find { |candidate| candidate.kind == :widget }

    expect(ids).to include("User#dashboard_user", "User#dashboard_admin")
    expect(widget.id).to match(%r{\AUser#dashboard_user/\w+\z})
    expect(widget.path).to eq("/cm_admin/users/dashboard_user/widget/#{widget.widget_id}")
    expect(widget).not_to be_needs_record
  end

  it "lists the import form of importable models only" do
    expect(page("Catalyst::Role", "Catalyst::Role#import").path).to eq("/cm_admin/cm_roles/import")
    expect(pages("DemoForm").map(&:id)).not_to include("DemoForm#import")
  end

  describe "Page#matches?" do
    let(:widget) { pages("User").find { |candidate| candidate.kind == :widget } }

    it "matches a model name, a page id, the page a widget belongs to, or a pattern" do
      expect(widget.matches?(["User"])).to be(true)
      expect(widget.matches?([widget.id])).to be(true)
      expect(widget.matches?(["User#dashboard_user"])).to be(true)
      expect(widget.matches?([/dashboard/])).to be(true)
    end

    it "does not match other models or pages" do
      expect(widget.matches?(["UserForm", "User#index"])).to be(false)
      expect(widget.matches?([])).to be(false)
    end
  end
end

RSpec.describe "cm_admin pages render options", type: :request do
  include SandboxedExampleGroups

  def example_ids(**options)
    group = sandboxed_group { it_behaves_like "catalyst pages render", **options }
    group.descendant_filtered_examples.map { |example| example.description.delete_prefix("renders ") }
  end

  it "only: keeps the named models and pages" do
    expect(example_ids(only: ["Catalyst::Role#import", "LeaveType"])).to contain_exactly(
      "Catalyst::Role#import", "LeaveType#index", "LeaveType#new", "LeaveType#show", "LeaveType#edit", "LeaveType#history"
    )
  end

  it "skip: drops a page, and a dashboard together with its widgets" do
    ids = example_ids(only: ["User"], skip: ["User#dashboard_user", "User#history"])

    expect(ids).to include("User#index", "User#dashboard_admin")
    expect(ids.grep(/dashboard_user|history/)).to be_empty
  end
end

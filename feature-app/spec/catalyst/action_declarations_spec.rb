require "rails_helper"

RSpec.describe "Action declarations" do
  let(:model_names) { [] }

  after do
    model_names.each do |name|
      Catalyst::Model.delete_entity(name)
      %W[#{name}Controller #{name}Policy].each { |const| Catalyst.send(:remove_const, const) if Catalyst.const_defined?(const, false) }
      Catalyst.constants.grep(/\A#{name}Policy.+Scope\z/).each { |const| Catalyst.send(:remove_const, const) }
    end
  end

  def build_model(&config)
    name = "ActionDeclarationProbe"
    ar_class = Class.new(ApplicationRecord) { self.table_name = "demo_forms" }
    stub_const(name, ar_class)
    model_names << name
    Catalyst::Model.new(ar_class) do
      actions only: %i[index show]
      instance_eval(&config)
    end
  end

  def action(model, name) = Catalyst::Models::Action.find_by(model, name:)

  it "registers scoped custom actions before any page block" do
    model = build_model do
      custom_action(name: "approve", on: :member, verb: :patch, display_type: :button) { nil }
      custom_action(name: "count", on: :collection, verb: :get, display_type: :route) { {} }
    end

    expect(action(model, "approve")).to have_attributes(parent: nil, route_type: "member", path: ":id/approve")
    expect(action(model, "count")).to have_attributes(parent: nil, route_type: "collection", path: "count", show_in: [])
    expect(model.custom_actions_for(:index_row).map(&:name)).to eq(["approve"])
    expect(model.custom_actions_for(:show_header).map(&:name)).to eq(["approve"])
  end

  it "selects explicit placements independently of surrounding page declarations" do
    model = build_model do
      show {}
      custom_action(name: "row_only", on: :member, verb: :post, display_type: :button, show_in: [:index_row]) { nil }
      custom_action(name: "header_only", on: :member, verb: :post, display_type: :button, show_in: [:show_header]) { nil }
      custom_action(name: "export", on: :collection, verb: :get, display_type: :button) { [] }
    end

    expect(action(model, "row_only").parent).to be_nil
    expect(model.custom_actions_for(:index_row).map(&:name)).to eq(["row_only"])
    expect(model.custom_actions_for(:show_header).map(&:name)).to eq(["header_only"])
    expect(model.custom_actions_for(:index_header).map(&:name)).to eq(["export"])
  end

  it "groups custom and bulk actions without leaking nested group metadata" do
    model = build_model do
      action_group "Workflow", icon_name: "fa fa-check" do
        custom_action(name: "approve", on: :member, verb: :patch, display_type: :button) { nil }
        action_group "Other" do
          bulk_action(name: "bulk_archive", display_type: :button) { |ids| ids }
        end
        bulk_action(name: "bulk_approve", display_type: :button) { |ids| ids }
      end
      bulk_action(name: "ungrouped", display_type: :button) { |ids| ids }
    end

    expect(action(model, "approve")).to have_attributes(group_name: "Workflow", group_icon_name: "fa fa-check")
    expect(action(model, "bulk_archive").group_name).to eq("Other")
    expect(action(model, "bulk_approve")).to have_attributes(group_name: "Workflow", group_icon_name: "fa fa-check")
    expect(action(model, "ungrouped").group_name).to be_nil
    expect(model.custom_actions_for(:index_header)).to be_empty
  end

  it "restores the enclosing action after custom and bulk forms" do
    model = build_model do
      index do
        custom_action name: "assign", on: :member, verb: :patch, display_type: :form_modal do
          form { section("Assignment") { form_field :name } }
          on_submit { :assigned }
        end
        bulk_action name: "bulk_assign", display_type: :form_modal do
          form { section("Assignment") { form_field :name } }
          on_submit { |ids| ids }
        end
        column :name
      end
      custom_action(name: "last", on: :collection, verb: :get, display_type: :route) { {} }
    end

    expect(model.available_fields[:index].map(&:field_name)).to eq([:name])
    expect(action(model, "assign").code_block.call).to eq(:assigned)
    expect(action(model, "bulk_assign").code_block.call([1])).to eq([1])
    expect(action(model, "last").parent).to be_nil
  end

  it "generates a separate hidden submit endpoint for form pages" do
    model = build_model do
      custom_action name: :change, on: :member, verb: :patch, display_type: :form_page do
        form { section("Details") { form_field :name } }
        on_submit { :updated }
      end
    end

    expect(action(model, "change")).to have_attributes(verb: :get, path: ":id/change", parent: nil)
    expect(action(model, "change_update")).to have_attributes(verb: :patch, path: ":id/change", parent: "change", show_in: [])
  end

  %i[member collection].each do |scope|
    it "builds top-level #{scope} page forms with their configured submit verb" do
      model = build_model do
        custom_action name: "change", on: scope, verb: :patch, display_type: :form_page do
          form { section("Details") { form_field :name } }
          on_submit { :updated }
        end
      end
      helper = Object.new.extend(Catalyst::ViewHelpers::FormHelper)
      helper.instance_variable_set(:@model, model)
      helper.instance_variable_set(:@current_action, action(model, "change"))
      helper.define_singleton_method(:associated_record_from_params) { nil }
      allow(helper).to receive(:form_with_mentioned_fields).and_return(:rendered)
      resource = (scope == :member) ? model.ar_model.new : model.ar_model.all

      expect(helper.generate_form(resource, model)).to eq(:rendered)
      expect(helper).to have_received(:form_with_mentioned_fields).with(an_instance_of(model.ar_model), model.available_fields[:change], :patch, action(model, "change"))
    end
  end

  it "preserves legacy nested declarations and show_on_index" do
    model = build_model do
      show do
        custom_action(name: "legacy", route_type: "member", path: ":id/legacy", verb: :patch, display_type: :button, show_on_index: false) { nil }
      end
    end

    expect(action(model, "legacy")).to have_attributes(parent: "show", route_type: "member")
    expect(model.custom_actions_for(:index_row)).to be_empty
    expect(model.custom_actions_for(:show_header).map(&:name)).to eq(["legacy"])
  end

  [
    {on: :invalid},
    {on: false},
    {name: nil, on: :member},
    {on: :member, route_type: :collection},
    {on: :member, show_in: [:index_header]},
    {on: :collection, show_in: [:index_row]},
    {on: :member, show_in: [:unknown]},
    {on: :member, show_in: nil},
    {on: :member, path: "approve"},
    {on: :collection, path: ":id/approve"}
  ].each do |options|
    it "rejects invalid action options #{options.inspect}" do
      expect do
        build_model do
          custom_action(name: "approve", verb: :patch, display_type: :button, **options) { nil }
        end
      end.to raise_error(ArgumentError)
    end
  end

  it "routes static collection paths before the member show path" do
    model = build_model do
      custom_action(name: "zzz_count", on: :collection, verb: :get, display_type: :route) { {} }
    end
    names = model.routing_actions.map(&:name)
    expect(names.index("zzz_count")).to be < names.index("show")
  end

  it "accepts the legacy route_type alias without a preceding page" do
    model = build_model do
      custom_action(name: "approve", route_type: :member, verb: :patch, display_type: :button) { nil }
    end
    expect(action(model, "approve")).to have_attributes(parent: nil, route_type: "member", path: ":id/approve")
  end

  it "rejects duplicate action names" do
    expect do
      build_model do
        custom_action(name: "approve", on: :member, verb: :patch, display_type: :button) { nil }
        bulk_action(name: "approve", display_type: :button) { nil }
      end
    end.to raise_error(ArgumentError, /already defined/)
  end
end

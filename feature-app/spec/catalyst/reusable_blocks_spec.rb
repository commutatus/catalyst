require "rails_helper"

RSpec.describe "Reusable catalyst blocks" do
  let(:model_names) { [] }

  after do
    model_names.each do |name|
      Catalyst::Model.delete_entity(name)
      %W[#{name}Controller #{name}Policy].each { |const| Catalyst.send(:remove_const, const) if Catalyst.const_defined?(const, false) }
      Catalyst.constants.grep(/\A#{name}Policy.+Scope\z/).each { |const| Catalyst.send(:remove_const, const) }
    end
  end

  def build_model(name, &config)
    ar_class = Class.new(ApplicationRecord) { self.table_name = "demo_forms" }
    stub_const(name, ar_class)
    model_names << name
    Catalyst::Model.new(ar_class) do
      actions only: %i[index show]
      instance_eval(&config)
    end
  end

  def section_field_names(section) = section.section_fields.map { |entry| entry[:object].field_name.to_s }

  def action(model, name) = Catalyst::Models::Action.find_by(model, name:)

  describe "#use_block" do
    before do
      stub_const("ProbeBlocks::INDEX_COLUMNS", proc do |header: "Name"|
        column(:name, header:)
        column :key
      end)
      stub_const("ProbeBlocks::DETAILS", proc do
        section "Shared Details" do
          field :name
        end
      end)
      stub_const("ProbeBlocks::CUSTOM_ACTION", proc do |display_if: ->(_) { true }|
        custom_action name: "archive", route_type: "member", verb: "patch", path: ":id/archive", display_type: :button, display_if: do
          params[:id]
        end
      end)
      stub_const("ProbeBlocks::FIELDS", proc do
        field :name
        field :key
      end)
      stub_const("ProbeBlocks::MODEL_NAME", proc { field ar_model.name.underscore })
    end

    it "evaluates the block in the action it is used in" do
      model = build_model("BlockProbeIndex") do
        index { use_block ProbeBlocks::INDEX_COLUMNS, header: "Title" }
      end

      columns = model.available_fields[:index]
      expect(columns.map(&:field_name)).to eq(%i[name key])
      expect(columns.first.header).to eq("Title")
    end

    it "shares one definition across several models" do
      models = %w[BlockProbeFirst BlockProbeSecond].map do |name|
        build_model(name) do
          show { tab(:profile, "") { use_block ProbeBlocks::DETAILS } }
        end
      end

      models.each do |model|
        section = model.available_fields[:show].find { |s| s.section_name == "Shared Details" }
        expect(section_field_names(section)).to eq(["name"])
      end
    end

    it "adds custom actions with per-model options" do
      first = build_model("BlockProbeActionsFirst") do
        show { use_block ProbeBlocks::CUSTOM_ACTION }
      end
      second = build_model("BlockProbeActionsSecond") do
        show { use_block ProbeBlocks::CUSTOM_ACTION, display_if: ->(record) { record.name == "archived" } }
      end

      expect(action(first, "archive")).to have_attributes(parent: "show", action_type: :custom, path: ":id/archive")
      expect(action(first, "archive").display_if.call(Struct.new(:name).new("draft"))).to be(true)
      expect(action(second, "archive").display_if.call(Struct.new(:name).new("draft"))).to be(false)
    end

    it "adds fields when used inside a section" do
      model = build_model("BlockProbeSection") do
        show { tab(:profile, "") { section("Details") { use_block ProbeBlocks::FIELDS } } }
      end

      section = model.available_fields[:show].find { |s| s.section_name == "Details" }
      expect(section_field_names(section)).to eq(%w[name key])
    end

    it "adds sections when used inside a row" do
      model = build_model("BlockProbeRow") do
        show { tab(:profile, "") { row { use_block ProbeBlocks::DETAILS } } }
      end

      row = model.available_fields[:show].find { |entity| entity.is_a?(Catalyst::Models::Row) }
      expect(row.sections.map(&:section_name)).to eq(["Shared Details"])
      expect(section_field_names(row.sections.first)).to eq(["name"])
    end

    it "exposes the configuring model as ar_model inside sections and rows" do
      model = build_model("BlockProbeModelName") do
        show do
          tab(:profile, "") do
            section("In Section") { use_block ProbeBlocks::MODEL_NAME }
            row { section("In Row") { use_block ProbeBlocks::MODEL_NAME } }
          end
        end
      end

      sections = model.available_fields[:show].flat_map { |entity| entity.is_a?(Catalyst::Models::Row) ? entity.sections : [entity] }
      expect(sections.map { |section| section_field_names(section) }).to all(eq(["block_probe_model_name"]))
    end

    it "raises a clear error when not given a proc" do
      expect { build_model("BlockProbeInvalid") { index { use_block :probe_missing } } }
        .to raise_error(ArgumentError, /use_block expects a Proc, got :probe_missing/)
    end
  end

  describe "feature app models" do
    it "builds the same approval actions for leave requests and compensatory leave credits" do
      leave_request = Catalyst::Model.find_by(name: "LeaveRequest")
      credit = Catalyst::Model.find_by(name: "CompensatoryLeaveCredit")

      [leave_request, credit].each do |model|
        %w[approve reject].each do |name|
          expect(action(model, name)).to have_attributes(parent: "show", display_type: :form_modal, verb: "patch", path: ":id/#{name}")
        end
      end

      approved_request = FactoryBot.build(:leave_request, status: :approved)
      approved_credit = FactoryBot.build(:compensatory_leave_credit, status: :approved)
      expect(action(leave_request, "reject").display_if.call(approved_request)).to be(true)
      expect(action(credit, "reject").display_if.call(approved_credit)).to be(false)
    end

    it "builds the status change log section from each model's statuses" do
      {"LeaveRequest" => ::LeaveRequest, "CompensatoryLeaveCredit" => ::CompensatoryLeaveCredit}.each do |name, klass|
        sections = Catalyst::Model.find_by(name:).available_fields[:show]
        log = sections.find { |section| section.section_name == "Status Change Log" }
        expected = klass.statuses.keys.flat_map { |status| ["#{status}_by_name", "#{status}_at"] } +
          %w[approval_comment rejection_comment]
        expect(section_field_names(log)).to eq(expected)
      end
    end
  end
end

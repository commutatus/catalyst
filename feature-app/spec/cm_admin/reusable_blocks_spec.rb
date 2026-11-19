require "rails_helper"

RSpec.describe "Reusable cm_admin blocks" do
  let(:model_names) { [] }
  let(:block_names) { [] }

  after do
    block_names.each { |name| CmAdmin.reusable_blocks.delete(name) }
    model_names.each do |name|
      CmAdmin::Model.delete_entity(name)
      %W[#{name}Controller #{name}Policy].each { |const| CmAdmin.send(:remove_const, const) if CmAdmin.const_defined?(const, false) }
      CmAdmin.constants.grep(/\A#{name}Policy.+Scope\z/).each { |const| CmAdmin.send(:remove_const, const) }
    end
  end

  def define_block(name, &)
    block_names << name
    CmAdmin.define_block(name, &)
  end

  def build_model(name, &config)
    ar_class = Class.new(ApplicationRecord) { self.table_name = "demo_forms" }
    stub_const(name, ar_class)
    model_names << name
    CmAdmin::Model.new(ar_class) do
      actions only: %i[index show]
      instance_eval(&config)
    end
  end

  def section_field_names(section) = section.section_fields.map { |entry| entry[:object].field_name.to_s }

  def action(model, name) = CmAdmin::Models::Action.find_by(model, name:)

  describe "CmAdmin.define_block" do
    it "registers the block under a symbol name" do
      block = define_block("probe_registry") { column :name }

      expect(CmAdmin.find_block(:probe_registry)).to eq(block)
    end

    it "raises when the same name is defined from another place" do
      define_block(:probe_duplicate) { column :name }

      expect { CmAdmin.define_block(:probe_duplicate) { column :key } }
        .to raise_error(ArgumentError, /:probe_duplicate is already defined/)
    end

    it "raises without a block" do
      expect { CmAdmin.define_block(:probe_without_block) }.to raise_error(ArgumentError, /needs a block/)
    end
  end

  describe "#use_block" do
    before do
      define_block(:probe_index_columns) do |header: "Name"|
        column(:name, header:)
        column :key
      end
      define_block(:probe_details) do
        cm_section "Shared Details" do
          field :name
        end
      end
      define_block(:probe_custom_action) do |display_if: ->(_) { true }|
        custom_action name: "archive", route_type: "member", verb: "patch", path: ":id/archive", display_type: :button, display_if: do
          params[:id]
        end
      end
    end

    it "evaluates the block in the action it is used in" do
      model = build_model("BlockProbeIndex") do
        cm_index { use_block :probe_index_columns, header: "Title" }
      end

      columns = model.available_fields[:index]
      expect(columns.map(&:field_name)).to eq(%i[name key])
      expect(columns.first.header).to eq("Title")
    end

    it "shares one definition across several models" do
      models = %w[BlockProbeFirst BlockProbeSecond].map do |name|
        build_model(name) do
          cm_show { tab(:profile, "") { use_block :probe_details } }
        end
      end

      models.each do |model|
        section = model.available_fields[:show].find { |s| s.section_name == "Shared Details" }
        expect(section_field_names(section)).to eq(["name"])
      end
    end

    it "adds custom actions with per-model options" do
      first = build_model("BlockProbeActionsFirst") do
        cm_show { use_block :probe_custom_action }
      end
      second = build_model("BlockProbeActionsSecond") do
        cm_show { use_block :probe_custom_action, display_if: ->(record) { record.name == "archived" } }
      end

      expect(action(first, "archive")).to have_attributes(parent: "show", action_type: :custom, path: ":id/archive")
      expect(action(first, "archive").display_if.call(Struct.new(:name).new("draft"))).to be(true)
      expect(action(second, "archive").display_if.call(Struct.new(:name).new("draft"))).to be(false)
    end

    it "accepts a proc" do
      model = build_model("BlockProbeProc") do
        cm_index { use_block(proc { column :value }) }
      end

      expect(model.available_fields[:index].map(&:field_name)).to eq([:value])
    end

    it "adds fields when used inside a section" do
      define_block(:probe_fields) do
        field :name
        field :key
      end
      model = build_model("BlockProbeSection") do
        cm_show { tab(:profile, "") { cm_section("Details") { use_block :probe_fields } } }
      end

      section = model.available_fields[:show].find { |s| s.section_name == "Details" }
      expect(section_field_names(section)).to eq(%w[name key])
    end

    it "adds sections when used inside a row" do
      model = build_model("BlockProbeRow") do
        cm_show { tab(:profile, "") { row { use_block :probe_details } } }
      end

      row = model.available_fields[:show].find { |entity| entity.is_a?(CmAdmin::Models::Row) }
      expect(row.sections.map(&:section_name)).to eq(["Shared Details"])
      expect(section_field_names(row.sections.first)).to eq(["name"])
    end

    it "raises a clear error for an undefined block" do
      expect { build_model("BlockProbeUndefined") { cm_index { use_block :probe_missing } } }
        .to raise_error(CmAdmin::Error, /Undefined cm_admin block :probe_missing/)
    end
  end

  describe "feature app models" do
    it "builds the same approval actions for leave requests and compensatory leave credits" do
      leave_request = CmAdmin::Model.find_by(name: "LeaveRequest")
      credit = CmAdmin::Model.find_by(name: "CompensatoryLeaveCredit")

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
        sections = CmAdmin::Model.find_by(name:).available_fields[:show]
        log = sections.find { |section| section.section_name == "Status Change Log" }
        expected = klass.statuses.keys.flat_map { |status| ["#{status}_by_name", "#{status}_at"] } +
          %w[approval_comment rejection_comment]
        expect(section_field_names(log)).to eq(expected)
      end
    end
  end
end

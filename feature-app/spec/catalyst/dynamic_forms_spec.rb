require "rails_helper"

RSpec.describe "Dynamic new/edit forms and sections" do
  let(:model_names) { [] }
  let(:record) { DemoForm.new(name: "Alpha") }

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
      actions only: %i[index show new create edit update]
      instance_eval(&config)
    end
  end

  def action(model, name) = Catalyst::Models::Action.find_by(model, name:)

  def field_names(section) = section.section_fields.map { |entry| entry[:object].field_name.to_s }

  def sections(entities) = entities.flat_map { |entity| entity.is_a?(Catalyst::Models::Row) ? entity.sections : [entity] }

  describe "section dynamic: true" do
    let(:model) do
      build_model("DynamicSectionProbe") do
        edit do
          section "Static" do
            form_field :name
          end
          section "Per record", dynamic: true do |record, associated_record|
            form_field :"name_#{record.name.downcase}"
            form_field :associated if associated_record
          end
        end
      end
    end
    let(:static_section) { model.available_fields[:edit].first }
    let(:dynamic_section) { model.available_fields[:edit].last }

    it "runs the block per record with the record and the associated record" do
      expect(field_names(dynamic_section)).to be_empty
      expect(field_names(dynamic_section.evaluate(record))).to eq(["name_alpha"])
      expect(field_names(dynamic_section.evaluate(DemoForm.new(name: "Bravo"), :parent))).to eq(%w[name_bravo associated])
    end

    it "declares the fields on a copy, leaving the shared section empty" do
      copy = dynamic_section.evaluate(record)

      expect(copy).not_to equal(dynamic_section)
      expect(dynamic_section.section_fields).to be_empty
    end

    it "leaves a section without dynamic: as it was" do
      expect(static_section).not_to be_dynamic
      expect(static_section.evaluate(record)).to equal(static_section)
      expect(field_names(static_section)).to eq(["name"])
    end

    it "keeps working inside a row" do
      model = build_model("DynamicRowSectionProbe") do
        edit do
          row do
            section "In row", dynamic: true do |record, _associated_record|
              form_field :"name_#{record.name.downcase}"
            end
          end
        end
      end
      section = model.available_fields[:edit].first.sections.first

      expect(field_names(section.evaluate(record))).to eq(["name_alpha"])
    end

    it "rejects a value that is neither a Boolean nor a proc" do
      expect do
        build_model("DynamicInvalidProbe") { edit { section("Bad", dynamic: :yes) { form_field :name } } }
      end.to raise_error(ArgumentError, /dynamic: expects true, false or a proc/)
    end
  end

  describe "section dynamic: proc" do
    let(:calls) { [] }
    let(:model) do
      calls = self.calls
      build_model("DynamicSectionProcProbe") do
        new do
          section "Job", dynamic: ->(record, _associated_record) { record.name.blank? } do |record, associated_record|
            calls << [record, associated_record]
            form_field :name
          end
        end
      end
    end
    let(:section) { model.available_fields[:new].first }

    it "runs the block per record when the proc returns true" do
      blank = DemoForm.new

      expect(field_names(section.evaluate(blank, :parent))).to eq(["name"])
      expect(calls).to eq([[blank, :parent]])
    end

    it "runs the block once without a record when the proc returns false" do
      first = section.evaluate(record, :parent)
      second = section.evaluate(DemoForm.new(name: "Bravo"))

      expect(field_names(first)).to eq(["name"])
      expect(second).to equal(first)
      expect(calls).to eq([[nil, nil]])
    end
  end

  describe "new/edit dynamic: true" do
    let(:model) do
      build_model("DynamicFormProbe") do
        edit dynamic: true do |record, associated_record|
          section "Details", dynamic: false do |section_record, section_associated_record|
            form_field :"name_#{section_record.name.downcase}"
            form_field :associated if section_associated_record
          end
          if record.name == "Alpha"
            row do
              section "Alpha only" do |row_record, _|
                form_field :"row_#{row_record.name.downcase}"
              end
            end
          end
          section "Associated" if associated_record
        end
      end
    end
    let(:edit_action) { action(model, "edit") }

    it "does not run the block when the model loads" do
      expect(model.available_fields[:edit]).to be_blank
      expect(edit_action).to be_dynamic_form
    end

    it "runs the block on each request with the record and the associated record" do
      alpha = edit_action.form_entities(model, record)
      bravo = edit_action.form_entities(model, DemoForm.new(name: "Bravo"), :parent)

      expect(sections(alpha).map(&:section_name)).to eq(["Details", "Alpha only"])
      expect(sections(bravo).map(&:section_name)).to eq(%w[Details Associated])
    end

    it "makes every section dynamic, whatever its own dynamic: says" do
      entities = edit_action.form_entities(model, record, :parent)

      details, row_section = sections(entities).values_at(0, 1)

      expect(sections(entities)).to all(be_dynamic)
      expect(field_names(details.evaluate(record, :parent))).to eq(%w[name_alpha associated])
      expect(field_names(row_section.evaluate(record))).to eq(["row_alpha"])
    end

    it "builds new entities on each request" do
      expect(edit_action.form_entities(model, record).first).not_to equal(edit_action.form_entities(model, record).first)
    end

    it "does not allow steps" do
      model = build_model("DynamicStepProbe") do
        new(dynamic: true) { step("One") { section("Details") { form_field :name } } }
      end

      expect { action(model, "new").form_entities(model, record) }.to raise_error(ArgumentError, /step can't be used/)
    end
  end

  describe "new/edit dynamic: proc" do
    let(:calls) { [] }
    let(:model) do
      calls = self.calls
      build_model("DynamicFormProcProbe") do
        new dynamic: ->(record, _associated_record) { record.name.present? } do |record, associated_record|
          calls << [record, associated_record]
          section "Static" do
            form_field :name
          end
          section "Marked", dynamic: true do |section_record, _|
            form_field :"name_#{section_record&.name.to_s.downcase}"
          end
        end
      end
    end
    let(:new_action) { action(model, "new") }

    it "makes the form dynamic when the proc returns true" do
      entities = new_action.form_entities(model, record, :parent)

      expect(calls).to eq([[record, :parent]])
      expect(entities).to all(be_dynamic)
    end

    it "builds the form once without a record, and only marked sections stay dynamic, when the proc returns false" do
      first = new_action.form_entities(model, DemoForm.new)
      second = new_action.form_entities(model, DemoForm.new)
      static, marked = first

      expect(second).to equal(first)
      expect(calls).to eq([[nil, nil]])
      expect(static).not_to be_dynamic
      expect(field_names(static)).to eq(["name"])
      expect(marked).to be_dynamic
      expect(field_names(marked.evaluate(record))).to eq(["name_alpha"])
    end
  end

  describe "resolving the fields a request can set" do
    def resolved_names(model, action_name, **)
      definition = Catalyst::FormDefinition.new(DemoForm, Catalyst::FormDefinition.entities_for(model, action_name))
      definition.resolved_definitions(record, nil, {}, **).flat_map(&:entries).map { |entry| entry.name.to_s }
    end

    before { allow(Rails.logger).to receive(:error) }

    it "skips a failing dynamic section in a static form and keeps the other fields" do
      model = build_model("FailingSectionProbe") do
        edit do
          section("Static") { form_field :name }
          section("Broken", dynamic: true) { |_record, _| raise "boom" }
        end
      end

      expect(resolved_names(model, :edit)).to eq(["name"])
      expect(Rails.logger).to have_received(:error).with(/RuntimeError: boom/)
    end

    it "raises when a dynamic form's block fails" do
      model = build_model("FailingFormProbe") do
        edit(dynamic: true) { |_record, _| raise "boom" }
      end

      expect { resolved_names(model, :edit) }.to raise_error(RuntimeError, "boom")
    end

    it "raises when a section of a dynamic form fails" do
      model = build_model("FailingFormSectionProbe") do
        edit dynamic: true do |_record, _|
          section("Static") { form_field :name }
          section("Broken") { |_section_record, _| raise "boom" }
        end
      end

      expect { resolved_names(model, :edit) }.to raise_error(RuntimeError, "boom")
    end

    it "leaves out hidden dynamic sections unless visible_only: false" do
      model = build_model("HiddenSectionProbe") do
        edit do
          section("Hidden", dynamic: true, display_if: ->(_record) { false }) { |_record, _| form_field :name }
        end
      end

      expect(resolved_names(model, :edit)).to be_empty
      expect(resolved_names(model, :edit, visible_only: false)).to eq(["name"])
    end
  end

  describe "rendering", type: :request do
    let!(:user) { catalyst_sign_in }
    let(:job) { FactoryBot.create(:job, title: "Designer") }
    let(:edit_action) { Catalyst::Models::Action.find_by(Catalyst::Model.find_by(name: "Job"), name: "edit") }

    around do |example|
      example.run
    ensure
      edit_action.form_block = nil
      edit_action.dynamic = false
    end

    it "renders the sections a dynamic edit form declares for the record" do
      edit_action.dynamic = true
      edit_action.form_block = proc do |record, _associated_record|
        section "Dynamic for #{record.title}" do |section_record, _|
          form_field :description, input_type: :text, label: "About #{section_record.title}"
        end
      end

      get catalyst_path(Job, :edit, job)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Dynamic for Designer", "About Designer")
    end
  end
end

require "rails_helper"

RSpec.describe "table_select form field", type: :helper do
  let(:option_class) { Struct.new(:id, :name) }
  let(:options) { [option_class.new(1, "Urgent"), option_class.new(2, "Important")] }
  let(:columns) { [{field: :name, label: "Tag"}] }
  let(:demo_form) { DemoForm.new(tag_ids: [2]) }

  before do
    helper.extend(CmAdmin::ViewHelpers)
    allow(Current).to receive(:user).and_return(nil)
  end

  def render_field(field)
    html = helper.form_with(model: demo_form, url: "/demo_forms") { |form| helper.input_field_for_column(form, field) }
    Capybara.string(html)
  end

  it "defaults to the index columns of the records' cm_admin model" do
    field = CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: [DemoForm.new(id: 1)])
    index_columns = CmAdmin::Model.find_by(name: "DemoForm").available_fields[:index]

    expect(field.columns_for(field.collection)).to eq(index_columns)
  end

  it "has no columns when the records have no cm_admin model and no block is given" do
    field = CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: options)

    expect(field.columns_for(options)).to eq([])
    expect(field.option_pairs(options).first).to eq([options.first.to_s, 1])
  end

  it "takes its columns from a block of column calls" do
    field = CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: options) do
      column :name, header: "Tag"
      column :id, field_type: :integer
    end

    expect(field.table_columns.map(&:field_name)).to eq(%i[name id])
    expect(render_field(field)).to have_css(".records-table-field thead th", text: "Tag")
  end

  describe "selection mode" do
    def field(name, **options)
      CmAdmin::Models::FormField.new(name, :table_select, collection: [], table_columns: columns, **options)
    end

    it "picks many rows for an array column and one row for a scalar column" do
      expect(field(:tag_ids).multiple_for?(DemoForm)).to be(true)
      expect(field(:name).multiple_for?(DemoForm)).to be(false)
    end

    it "lets the multiple option override what the model says" do
      expect(field(:tag_ids, multiple: false).multiple_for?(DemoForm)).to be(false)
      expect(field(:name, multiple: true).multiple_for?(DemoForm)).to be(true)
    end
  end

  describe "submitted value" do
    it "submits the primary key for an association, whatever the first column is" do
      field = CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: options) do
        column :name, header: "Tag"
      end

      expect(field.resolved_value_method(options)).to eq(:id)
      expect(field.option_pairs(options)).to eq([["Urgent", 1], ["Important", 2]])
    end

    it "submits the first column for a plain field" do
      field = CmAdmin::Models::FormField.new(:owner_code, :table_select, collection: options) do
        column :name, header: "Owner"
      end

      expect(field.resolved_value_method(options)).to eq(:name)
      expect(field.option_pairs(options)).to eq([["Urgent", "Urgent"], ["Important", "Important"]])
    end

    it "uses an explicit value_method over the default" do
      field = CmAdmin::Models::FormField.new(:owner_code, :table_select, collection: options, value_method: :name) do
        column :id
      end

      expect(field.resolved_value_method(options)).to eq(:name)
    end
  end

  describe "for MCP" do
    let(:field) { CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: options, table_columns: columns) }

    it "turns its records into [label, value] pairs" do
      expect(field.option_pairs(options)).to eq([["Urgent", 1], ["Important", 2]])
    end

    it "leaves other inputs' options alone" do
      select = CmAdmin::Models::FormField.new(:tag_ids, :multi_select, collection: [["Urgent", 1]])

      expect(select.option_pairs([["Urgent", 1]])).to eq([["Urgent", 1]])
    end

    it "describes the field as an array limited to the records' values" do
      schema = CmAdmin::Mcp::ToolSchema.form_field_schema(field, DemoForm)

      expect(Array(schema[:type])).to include("array")
      expect(schema[:items][:enum]).to eq([1, 2])
    end
  end

  it "renders the collection as selectable rows with the current value checked" do
    field = CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: options, table_columns: columns)
    page = render_field(field)

    expect(page).to have_css(".records-table-field table.index-table thead th", text: "Tag")
    expect(page).to have_css("input[type='checkbox'][name='demo_form[tag_ids][]'][value='1'][data-cm-id='tag_ids']")
    expect(page).to have_css("tr.body-row input[name='demo_form[tag_ids][]'][value='2'][checked]")
  end

  it "renders radio buttons when multiple is false" do
    field = CmAdmin::Models::FormField.new(:tag_ids, :table_select, collection: options, table_columns: columns, multiple: false)
    page = render_field(field)

    expect(page).to have_css("input[type='radio'][name='demo_form[tag_ids]']", count: 2)
  end
end

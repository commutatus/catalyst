require "rails_helper"

RSpec.describe Catalyst::TableColumn do
  describe ".wrap" do
    it "normalizes an index column" do
      column = described_class.wrap(Catalyst::Models::Column.new("status", field_type: :badge, header: "State"))

      expect(column).to have_attributes(name: "status", label: "State", field_type: "badge")
      expect(column.renderable).to be_a(Catalyst::Models::Column)
    end

    it "normalizes a show field" do
      column = described_class.wrap(Catalyst::Models::Field.new(:title, label: "Headline"))

      expect(column).to have_attributes(name: :title, label: "Headline", field_type: "string")
    end

    it "normalizes a form field, using its input type and header attributes" do
      field = Catalyst::Models::FormField.new(:title, :string, header_html_attrs: {"data-width" => "wide"})
      column = described_class.wrap(field)

      expect(column).to have_attributes(name: :title, label: "Title", field_type: "string", renderable: nil)
      expect(column.header_attrs).to include("data-width" => "wide")
    end

    it "normalizes a dashboard hash into a renderable column" do
      column = described_class.wrap({field: :title, label: "Headline", field_type: :string})

      expect(column).to have_attributes(name: :title, label: "Headline")
      expect(column.renderable).to be_a(Catalyst::Models::Column)
    end

    it "returns a TableColumn unchanged" do
      column = described_class.new(name: "title")

      expect(described_class.wrap(column)).to equal(column)
    end

    it "applies overrides on top of the source" do
      column = described_class.wrap(Catalyst::Models::Column.new("title"), hidden: true, label: "Override")

      expect(column).to be_hidden
      expect(column.label).to eq("Override")
    end

    it "applies overrides on top of a TableColumn source" do
      column = described_class.new(name: "title", label: "Title")

      wrapped = described_class.wrap(column, hidden: true, html_attrs: {"data-column-name" => "title"})

      expect(wrapped).not_to equal(column)
      expect(wrapped).to be_hidden
      expect(wrapped.name).to eq("title")
      expect(wrapped.label).to eq("Title")
      expect(wrapped.header_attrs).to include(:class => "d-none", "data-column-name" => "title")
    end
  end

  it "adds d-none to the header and cell attributes when hidden" do
    column = described_class.new(name: "title", hidden: true, html_attrs: {"data-column-name" => "title"})

    expect(column.header_attrs).to include(:class => "d-none", "data-column-name" => "title", "data-field-type" => "string")
    expect(column.cell_attrs).to include(:class => "d-none", "data-column-name" => "title")
  end

  it "labels each cell with the translated header for the mobile card layout" do
    expect(described_class.new(name: "title", label: "Title").cell_attrs).to include("data-label" => "Title")
  end

  it "is visible unless display_if says otherwise" do
    expect(described_class.new(name: "title")).to be_visible_to(nil)
    expect(described_class.new(name: "title", display_if: ->(user) { user == :admin })).to be_visible_to(:admin)
    expect(described_class.new(name: "title", display_if: ->(user) { user == :admin })).not_to be_visible_to(:guest)
  end

  it "translates the label and renders a blank header without one" do
    expect(described_class.new(name: "title", label: "Title").header_text).to eq("Title")
    expect(described_class.new(name: "title").header_text).to eq("")
  end

  describe "#to_h" do
    it "round-trips a column through plain data, dropping procs" do
      source = Catalyst::Models::Column.new("status", field_type: :badge, header: "State",
        badge_class: {live: "ct-badge-green"}, ct_css_class: "status-col", display_if: ->(_user) { true })
      data = described_class.wrap(source).to_h

      expect(data).to include(field: "status", header: "State", field_type: :badge,
        badge_class: {live: "ct-badge-green"}, ct_css_class: "status-col")
      expect(data.values).to all(satisfy { |value| !value.is_a?(Proc) })
      expect(described_class.wrap(data)).to have_attributes(
        name: "status", label: "State", field_type: "badge", css_class: "status-col"
      )
    end

    it "round-trips hidden and html_attrs" do
      column = described_class.new(name: "secret", hidden: true, html_attrs: {data: {foo: "bar"}})
      restored = described_class.wrap(column.to_h)

      expect(restored.hidden?).to be(true)
      expect(restored.html_attrs).to eq(data: {foo: "bar"})
    end
  end
end

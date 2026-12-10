require "rails_helper"

RSpec.describe Catalyst::Models::Importer do
  def build_importer(acceptable_format: described_class::DEFAULT_ACCEPTABLE_FORMAT)
    described_class.new(
      class_name: "UserImporter",
      importer_type: :default_importer,
      route_type: :collection,
      display_if: nil,
      acceptable_format:
    )
  end

  it "defaults to CSV and XLSX uploads" do
    expect(build_importer.acceptable_format).to eq(%w[.csv .xlsx])
  end

  it "normalizes a comma-separated format list" do
    importer = build_importer(acceptable_format: ".csv, .xlsx")

    expect(importer.acceptable_format).to eq(%w[.csv .xlsx])
  end

  it "normalizes array and comma-separated values together" do
    importer = build_importer(acceptable_format: [".csv", ".xlsx,.tsv"])

    expect(importer.acceptable_format).to eq(%w[.csv .xlsx .tsv])
  end

  it "allows every file format when configured with nil" do
    expect(build_importer(acceptable_format: nil).acceptable_format).to eq([])
  end
end

RSpec.describe Catalyst::Model, "importable file formats" do
  let(:model_names) { [] }

  after do
    model_names.each do |name|
      Catalyst::Model.delete_entity(name)
      %W[#{name}Controller #{name}Policy].each { |const| Catalyst.send(:remove_const, const) if Catalyst.const_defined?(const, false) }
      Catalyst.constants.grep(/\A#{name}Policy.+Scope\z/).each { |const| Catalyst.send(:remove_const, const) }
    end
  end

  def build_model(name, &block)
    ar_class = Class.new(ApplicationRecord) { self.table_name = "constants" }
    stub_const(name, ar_class)
    model_names << name
    Catalyst::Model.new(ar_class, &block)
  end

  def import_file_field(model)
    model.available_fields[:import].grep(Catalyst::Models::Section).flat_map(&:section_fields).filter_map do |field|
      field[:object] if field[:object].is_a?(Catalyst::Models::FormField)
    end.find { |field| field.field_name == :import_file }
  end

  it "adds the default accept formats to the import file input" do
    model = build_model("ImportFormatDefaultProbe") do
      actions only: []
      importable class_name: "UserImporter", importer_type: :default_importer
    end

    expect(import_file_field(model).html_attrs[:accept]).to eq(".csv,.xlsx")
  end

  it "uses the configured accept formats on the import file input" do
    model = build_model("ImportFormatCustomProbe") do
      actions only: []
      importable class_name: "UserImporter", importer_type: :default_importer, acceptable_format: ".csv"
    end

    expect(import_file_field(model).html_attrs[:accept]).to eq(".csv")
  end

  it "omits accept when every file format is allowed" do
    model = build_model("ImportFormatUnrestrictedProbe") do
      actions only: []
      importable class_name: "UserImporter", importer_type: :default_importer, acceptable_format: nil
    end

    expect(import_file_field(model).html_attrs).not_to have_key(:accept)
  end
end

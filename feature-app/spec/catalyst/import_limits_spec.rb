require "rails_helper"

RSpec.describe "Import limits" do
  include ActiveJob::TestHelper

  let(:user) { FactoryBot.create(:user) }
  let(:importer_class) do
    Class.new(Catalyst::BaseImporter) do
      def self.imported = @imported ||= []

      private

      def process_row(row, _line_number) = self.class.imported << row[:name]
    end
  end

  around do |example|
    limits = Catalyst.config.import_limits
    example.run
  ensure
    Catalyst.config.import_limits = limits
    Current.reset
  end

  def file_import(content, filename)
    Catalyst::FileImport.new(associated_model_name: "Catalyst::Role", added_by: user, importer_class_name: "PermissionsImporter",
      import_type: :custom_importer, import_file: {io: StringIO.new(content), filename:})
  end

  def xlsx(rows)
    package = Axlsx::Package.new
    package.workbook.add_worksheet { |sheet| rows.each { |row| sheet.add_row(row) } }
    package.to_stream.read
  end

  def csv(count) = "name\n#{Array.new(count) { |i| "Row #{i}\n" }.join}"

  describe "config" do
    it "keeps the defaults of limits that are left out" do
      Catalyst.config.import_limits = {max_uncompressed_size: nil}

      expect(Catalyst.config.import_limits).to include(max_uncompressed_size: nil, max_file_size: 20.megabytes)
    end

    it "rejects a value that is not a hash" do
      expect { Catalyst.config.import_limits = nil }.to raise_error(ArgumentError, /must be a Hash/)
    end

    it "rejects unknown limits" do
      expect { Catalyst.config.import_limits = {max_row: 1} }.to raise_error(ArgumentError, /max_row/)
    end
  end

  describe "upload checks" do
    it "rejects a file over the size limit" do
      Catalyst.config.import_limits = {max_file_size: 10}
      import = file_import(csv(5), "a.csv")

      expect(import).not_to be_valid
      expect(import.errors[:import_file]).to eq(["is too large (maximum is 10 Bytes)"])
    end

    it "rejects other file types" do
      expect(file_import("x", "a.exe")).not_to be_valid
      expect(file_import("x", "a")).not_to be_valid
      expect(file_import(csv(1), "A.CSV")).to be_valid
    end

    it "skips limits set to nil" do
      Catalyst.config.import_limits = {max_file_size: nil, allowed_extensions: nil}

      expect(file_import("{}", "a.json")).to be_valid
    end

    it "still updates an import saved before a limit was lowered" do
      import = file_import(csv(5), "a.csv").tap(&:save!)
      Catalyst.config.import_limits = {max_file_size: 1}

      expect(import.reload.update(status: :in_progress)).to be(true)
    end
  end

  describe Catalyst::BaseImporter do
    def run(content, filename)
      importer_class.new(file_import: file_import(content, filename).tap(&:save!)).tap(&:run!)
    end

    it "imports CSV and XLSX files within the limits" do
      {"a.csv" => csv(2), "a.xlsx" => xlsx([["name"], ["Row 0"], ["Row 1"]])}.each do |filename, content|
        importer_class.imported.clear

        expect(run(content, filename).import_status).to eq(:success)
        expect(importer_class.imported).to eq(["Row 0", "Row 1"])
      end
    end

    it "rejects an XLSX file that is too large once unzipped, without parsing it" do
      Catalyst.config.import_limits = {max_uncompressed_size: 1.kilobyte}
      expect(Roo::Spreadsheet).not_to receive(:open)
      importer = run(xlsx([["name"], ["Row 0"]]), "a.xlsx")

      expect(importer.import_status).to eq(:failed)
      expect(importer.invalid_rows.map(&:errors)).to eq(["File is too large once unzipped (maximum is 1 KB)"])
    end
  end

  describe PermissionsImporter do
    let(:rows) { [["Role Name"], ["Limit A"], ["Limit B"]] }

    def run(content, filename)
      described_class.new(file_import: file_import(content, filename).tap(&:save!)).tap(&:run!)
    end

    it "imports files within the limits" do
      expect(run(xlsx(rows), "a.xlsx").import_status).to eq(:success)
      expect(Catalyst::Role.where(name: ["Limit A", "Limit B"]).count).to eq(2)
    end

    it "creates nothing when an XLSX file is too large once unzipped" do
      Catalyst.config.import_limits = {max_uncompressed_size: 1.kilobyte}
      importer = run(xlsx(rows), "a.xlsx")

      expect(importer.import_status).to eq(:failed)
      expect(importer.invalid_rows.sole.errors).to eq("File is too large once unzipped (maximum is 1 KB)")
      expect(Catalyst::Role.where(name: ["Limit A", "Limit B"])).to be_empty
    end
  end
end

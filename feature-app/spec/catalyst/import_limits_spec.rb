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
      Catalyst.config.import_limits = {max_rows: nil}

      expect(Catalyst.config.import_limits).to include(max_rows: nil, max_file_size: 20.megabytes)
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

    before { Catalyst.config.import_limits = {max_rows: 2} }

    it "accepts files at the row limit" do
      expect(run(csv(2), "a.csv").import_status).to eq(:success)
    end

    it "stops at the row limit and keeps the rows before it" do
      {"a.csv" => csv(4), "a.xlsx" => xlsx([["name"], ["Row 0"], ["Row 1"], ["Row 2"]])}.each do |filename, content|
        importer_class.imported.clear
        importer = run(content, filename)

        expect(importer_class.imported).to eq(["Row 0", "Row 1"])
        expect(importer.import_status).to eq(:partial_success)
        expect(importer.invalid_rows.map(&:errors)).to eq(["File has too many rows (maximum is 2)"])
      end
    end

    it "fails the whole import when it uses a transaction" do
      importer_class.define_singleton_method(:use_transaction?) { true }

      expect(run(csv(4), "a.csv").import_status).to eq(:failed)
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
      Catalyst.config.import_limits = {max_rows: 2}

      expect(run(xlsx(rows), "a.xlsx").import_status).to eq(:success)
      expect(Catalyst::Role.where(name: ["Limit A", "Limit B"]).count).to eq(2)
    end

    it "creates nothing when a limit is exceeded" do
      [{max_rows: 1}, {max_uncompressed_size: 1.kilobyte}].each do |limits|
        Catalyst.config.import_limits = limits
        importer = run(xlsx(rows), "a.xlsx")

        expect(importer.import_status).to eq(:failed)
        expect(importer.invalid_rows.sole.errors).to start_with("File ")
      end
      expect(Catalyst::Role.where(name: ["Limit A", "Limit B"])).to be_empty
    end

    it "checks the rows of CSV files" do
      Catalyst.config.import_limits = {max_rows: 1}

      expect(run(rows.map { |row| "#{row.first}\n" }.join, "a.csv").import_status).to eq(:failed)
    end
  end
end

require "rails_helper"

RSpec.describe "Attachable concern copied by catalyst:add_graphql" do
  let(:model) do
    template = Catalyst::Engine.root.join("lib/generators/catalyst/templates/concerns/attachable.rb").read
    stub_const("AttachableTemplate", Module.new.tap { |namespace| namespace.module_eval(template) })

    Class.new(DemoForm) do
      include AttachableTemplate::Attachable

      def self.name = "DemoForm"
      def self.attachment_types = %i[image documents]
    end
  end
  let(:record) { model.find(FactoryBot.create(:demo_form).id).tap { |record| record.send(:add_accessors_for_attachment_types) } }
  let(:new_attributes) { FactoryBot.attributes_for(:demo_form).merge(user: FactoryBot.create(:user)) }
  let(:outside_file) { Rails.root.join("attachable_outside_tmp.txt") }

  after { FileUtils.rm_f(outside_file) }

  def upload(filename, data = "hello", type: "text/plain") = {filename:, content: "data:#{type};base64,#{Base64.strict_encode64(data)}"}

  it "leaves files outside tmp alone when the filename walks up the directories" do
    File.write(outside_file, "original")
    record.image_file = upload("../attachable_outside_tmp.txt")

    record.save_attachment

    expect(File.read(outside_file)).to eq("original")
    expect(record.image.filename.to_s).to eq("attachable_outside_tmp.txt")
    expect(record.image.download).to eq("hello")
  end

  it "attaches every file of a list" do
    record.documents_file = [upload("a.txt", "first"), upload("b.txt", "second")]

    record.save_attachment

    expect(record.documents.map { |document| [document.filename.to_s, document.download] }).to eq([["a.txt", "first"], ["b.txt", "second"]])
  end

  ["not a data uri", "data:text/plain,hello", nil].each do |content|
    it "reports #{content.inspect} as a validation error" do
      record.image_file = {filename: "a.txt", content:}

      expect { record.save_attachment }.to raise_error(ActiveRecord::RecordInvalid, /Image is not a valid file/)
    end
  end

  it "rejects a file over the size limit" do
    model.define_singleton_method(:attachment_max_size) { 4 }
    record.image_file = upload("a.txt", "hello")

    expect { record.save_attachment }.to raise_error(ActiveRecord::RecordInvalid, /Image is too large/)
    record.image_file = upload("a.txt", "four")
    expect { record.save_attachment }.to change { record.image.attached? }.to(true)
  end

  it "defaults the size limit to 1 GB and uses one set in a parent class" do
    expect(model.attachment_max_size).to eq(1.gigabyte)

    parent = Class.new(DemoForm) { def self.attachment_max_size = 4 }
    child = Class.new(parent) { include AttachableTemplate::Attachable }
    expect(child.attachment_max_size).to eq(4)
  end

  it "rejects an oversized upload before decoding it" do
    model.define_singleton_method(:attachment_max_size) { 4 }
    record.image_file = upload("a.txt", "a" * 100)

    expect(Base64).not_to receive(:decode64)
    expect { record.save_attachment }.to raise_error(ActiveRecord::RecordInvalid, /Image is too large/)
  end

  it "neither creates the record nor attaches anything when an upload of another attachment is rejected" do
    new_record = model.new(new_attributes)
    new_record.image_file = upload("a.txt")
    new_record.documents_file = [{filename: "b.txt", content: "bad"}]

    expect { new_record.save_with_attachments }.to raise_error(ActiveRecord::RecordInvalid)
    expect([new_record.persisted?, ActiveStorage::Attachment.count]).to eq([false, 0])
  end

  it "creates the record and attaches its uploads" do
    new_record = model.new(new_attributes.merge(image_file: upload("a.txt")))

    new_record.save_with_attachments

    expect(model.find(new_record.id).image.download).to eq("hello")
  end

  it "keeps the saved attributes when an update has a rejected upload" do
    expect { record.update!(name: "Changed", image_file: {filename: "a.txt", content: "bad"}) }
      .to raise_error(ActiveRecord::RecordInvalid)
    expect(record.reload.name).not_to eq("Changed")

    expect(record.update!(name: "Changed", image_file: upload("a.txt"))).to be(true)
    expect([record.reload.name, record.image.attached?]).to eq(["Changed", true])
  end

  it "checks the real type of a file against the allowed types, not the one the client sent" do
    model.define_singleton_method(:attachment_content_types) { |attachment_type| %w[image/png] if attachment_type == :image }
    record.image_file = upload("a.png", "%PDF-1.4", type: "image/png")

    expect { record.save_attachment }.to raise_error(ActiveRecord::RecordInvalid, /Image has a file type that is not allowed/)

    record.image_file = upload("a.png", "\x89PNG\r\n\x1A\n".b, type: "image/png")
    record.documents_file = [upload("b.pdf", "%PDF-1.4", type: "application/pdf")]
    record.save_attachment
    expect([record.image.attached?, record.documents.size]).to eq([true, 1])
  end

  it "attaches nothing when one file of a list is invalid" do
    record.documents_file = [upload("a.txt"), {filename: "b.txt", content: "bad"}]

    expect { record.save_attachment }.to raise_error(ActiveRecord::RecordInvalid)
    expect(record.reload.documents).to be_empty
  end
end

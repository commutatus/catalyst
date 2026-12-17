require "rails_helper"

RSpec.describe Catalyst::Mcp::RichText do
  before { Current.reset }
  after { Current.reset }

  let(:blob) do
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("png"), filename: "logo.png", content_type: "image/png")
  end
  let(:signed_id) { blob.signed_id(purpose: Catalyst::Mcp::Upload::SIGNED_ID_PURPOSE) }

  describe ".with_attachments" do
    it "replaces signed-id placeholders with Action Text attachments" do
      html = described_class.with_attachments(
        %(<p>Logo</p><action-text-attachment signed-id="#{signed_id}" caption="Our logo"></action-text-attachment>)
      )
      node = Nokogiri::HTML::DocumentFragment.parse(html).at_css("action-text-attachment")

      expect(node["sgid"]).to eq(blob.attachable_sgid)
      expect(node["signed-id"]).to be_nil
      expect(node["caption"]).to eq("Our logo")
      expect(node["content-type"]).to eq("image/png")
      expect(html).to start_with("<p>Logo</p>")
    end

    it "leaves HTML without upload placeholders unchanged" do
      html = "<p>Hello <strong>world</strong></p>"

      expect(described_class.with_attachments(html)).to equal(html)
    end

    it "passes non-string values through" do
      expect(described_class.with_attachments(nil)).to be_nil
    end

    it "rejects invalid signed ids" do
      expect { described_class.with_attachments(%(<action-text-attachment signed-id="bad"></action-text-attachment>)) }
        .to raise_error(ArgumentError, "signed_id is not valid or has expired")
    end
  end

  describe "rich text form fields" do
    let(:ct_model) { Catalyst::Model.find_by(name: "DemoForm") }
    let(:form_input) do
      action = Catalyst::Models::Action.find_by(ct_model, name: "new")
      section = Catalyst::Models::Section.new("Details", action, ct_model, nil, nil, nil) do
        form_field :content, input_type: :rich_text, helper_text: "Body copy"
      end
      Catalyst::Mcp::FormInput.new(DemoForm, [section])
    end

    it "describes the field as HTML with attachment instructions after its helper text" do
      schema = form_input.schema.deep_stringify_keys["properties"]["content"]

      expect(schema["type"]).to eq(%w[string null])
      expect(schema["x-content-type"]).to eq("text/html")
      expect(schema["description"]).to start_with("Content. Body copy. Rich text as HTML")
      expect(schema["description"]).to include("action-text-attachment signed-id")
    end

    it "converts embedded uploads when building attributes" do
      html = %(<action-text-attachment signed-id="#{signed_id}"></action-text-attachment>)
      record = DemoForm.new

      record.assign_attributes(form_input.attributes_for({"content" => html}, record:))

      expect(record.content.body.attachables).to eq([blob])
    end
  end
end

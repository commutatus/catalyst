require "rails_helper"

RSpec.describe Catalyst::Mcp::Tools::Global::FileUploadRequestTool do
  let(:tool) { described_class }

  before do
    ActiveStorage::Current.url_options = {host: "www.example.com"}
    Catalyst::Current.user_permissions = [OpenStruct.new(action_name: "create")]
    allow(Catalyst::Authorization).to receive(:load_permissions)
    allow(::Current).to receive(:user).and_return(
      FactoryBot.build(:user, cm_role: FactoryBot.build(:cm_role, is_catalyst_ai_enabled: true))
    )
  end

  after do
    ActiveStorage::Current.reset
    Catalyst::Current.reset
  end

  def call_tool(args)
    response = tool.call(**args.symbolize_keys)
    [response, JSON.parse(response.content.first[:text])]
  end

  describe "tool registration" do
    it "is registered as a global tool that writes" do
      expect(Catalyst::Mcp::Server::GLOBAL_TOOLS).to include(described_class)
      expect(tool.tool_name).to eq("file_upload_request")
      expect(tool.annotations_value.read_only_hint).to be(false)
    end

    it "requires filename and byte_size" do
      expect(tool.input_schema_value.to_h.deep_stringify_keys["required"]).to eq(%w[filename byte_size checksum])
    end
  end

  describe "#call" do
    it "returns the upload url, headers and a signed_id" do
      response, data = call_tool("filename" => "logo.png", "content_type" => "image/png", "byte_size" => 3, "checksum" => Digest::MD5.base64digest("png"))

      expect(response.error?).to be(false)
      expect(data).to include("upload_url", "upload_headers", "signed_id")
    end

    it "returns forbidden when the user has no create or update permission" do
      Catalyst::Current.user_permissions = [OpenStruct.new(action_name: "index")]
      response, data = call_tool("filename" => "logo.png", "byte_size" => 3, "checksum" => Digest::MD5.base64digest("png"))

      expect(response.error?).to be(true)
      expect(data["error"]).to eq("Forbidden")
    end

    it "returns an error for files over the size limit" do
      response, data = call_tool("filename" => "huge.mp4", "byte_size" => Catalyst::Mcp::Upload::MAX_UPLOAD_BYTES + 1, "checksum" => Digest::MD5.base64digest("x"))

      expect(response.error?).to be(true)
      expect(data["message"]).to eq("file exceeds the upload size limit")
    end
  end
end

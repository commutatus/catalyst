require "rails_helper"

RSpec.describe CmAdmin::Mcp::Upload do
  describe ".attachable" do
    it "decodes base64 and ignores a data URL prefix" do
      attachable = described_class.attachable("base64" => "data:image/png;base64,#{Base64.strict_encode64("png")}", "filename" => "a.png")

      expect(attachable).to be_a(ActionDispatch::Http::UploadedFile)
      expect(attachable.original_filename).to eq("a.png")
      expect(attachable.read).to eq("png")
    end

    it "rejects base64 that cannot be decoded" do
      expect { described_class.attachable("base64" => "%%%", "filename" => "a.png") }.to raise_error(ArgumentError, "base64 is not valid")
    end

    it "requires base64 or url" do
      expect { described_class.attachable({"filename" => "a.png"}) }.to raise_error(ArgumentError, "file needs base64 or url")
    end

    it "rejects non-http urls" do
      expect { described_class.attachable("url" => "file:///etc/passwd") }.to raise_error(ArgumentError, "url must be http or https")
    end

    it "rejects hosts that resolve to private or loopback addresses" do
      %w[http://localhost/a.png http://127.0.0.1/a.png http://10.0.0.5/a.png http://169.254.169.254/latest http://[::1]/a.png].each do |url|
        expect { described_class.attachable("url" => url) }.to raise_error(ArgumentError, "url host is not allowed"), url
      end
    end

    def stub_remote_response(response)
      http = Net::HTTP.new("files.example.com", 443)
      allow(described_class).to receive(:public_address).and_return("93.184.216.34")
      allow(Net::HTTP).to receive(:new).and_return(http)
      allow(http).to receive(:start).and_yield
      allow(http).to receive(:request).and_yield(response)
    end

    it "fails when the remote server does not return a success" do
      stub_remote_response(Net::HTTPNotFound.new("1.1", "404", "Not Found"))

      expect { described_class.attachable("url" => "https://files.example.com/a.png") }.to raise_error(ArgumentError, "url responded with 404")
    end

    it "stops reading url downloads at the size limit" do
      stub_const("CmAdmin::Mcp::Upload::MAX_UPLOAD_BYTES", 3)
      response = Net::HTTPOK.new("1.1", "200", "OK")
      allow(response).to receive(:read_body).and_yield("abcd")
      stub_remote_response(response)

      expect { described_class.attachable("url" => "https://files.example.com/a.png") }.to raise_error(ArgumentError, "file exceeds the upload size limit")
    end

    it "rejects base64 payloads over the size limit before decoding" do
      stub_const("CmAdmin::Mcp::Upload::MAX_UPLOAD_BYTES", 3)

      expect { described_class.attachable("base64" => "YWJjZA==", "filename" => "a.png") }.to raise_error(ArgumentError, "file exceeds the upload size limit")
    end
  end
end

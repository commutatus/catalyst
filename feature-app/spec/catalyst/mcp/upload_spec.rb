require "rails_helper"

RSpec.describe Catalyst::Mcp::Upload do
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
      expect { described_class.attachable({"filename" => "a.png"}) }.to raise_error(ArgumentError, "file needs signed_id, base64 or url")
    end

    it "rejects non-http urls" do
      expect { described_class.attachable("url" => "file:///etc/passwd") }.to raise_error(ArgumentError, "url must be http or https")
    end

    it "rejects hosts that resolve to private or loopback addresses" do
      %w[http://localhost/a.png http://127.0.0.1/a.png http://10.0.0.5/a.png http://169.254.169.254/latest http://[::1]/a.png].each do |url|
        expect { described_class.attachable("url" => url) }.to raise_error(ArgumentError, "url host is not allowed"), url
      end
    end

    it "rejects reserved and translated addresses" do
      %w[198.18.0.1 192.0.0.8 224.0.0.1 240.0.0.1 :: 64:ff9b::a00:5 2002:a00:5:: ::ffff:10.0.0.5].each do |ip|
        allow(Addrinfo).to receive(:getaddrinfo).and_return([Addrinfo.tcp("93.184.216.34", 443), Addrinfo.tcp(ip, 443)])

        expect { described_class.attachable("url" => "https://files.example.com/a.png") }.to raise_error(ArgumentError, "url host is not allowed"), ip
      end
    end

    it "rejects urls on other ports" do
      expect(Addrinfo).not_to receive(:getaddrinfo)

      expect { described_class.attachable("url" => "http://files.example.com:6379/a.png") }.to raise_error(ArgumentError, "url must use port 80 or 443")
    end

    context "with a remote server" do
      let(:url_file) { {"url" => "https://files.example.com/a.png"} }
      let(:limit_message) { "file exceeds the 3 Bytes limit for url and base64 uploads, use file_upload_request instead" }

      def stub_remote_response(response, chunks: [], &while_reading)
        response.define_singleton_method(:read_body) do |&block|
          while_reading&.call
          chunks.each(&block)
        end
        http = Net::HTTP.new("files.example.com", 443)
        allow(described_class).to receive(:public_address).and_return("93.184.216.34")
        allow(Net::HTTP).to receive(:new).and_return(http)
        allow(http).to receive(:start) { |&block| block.call }
        allow(http).to receive(:request) { |_request, &block|
          block.call(response)
          response
        }
      end

      def ok_response(headers = {})
        Net::HTTPOK.new("1.1", "200", "OK").tap { |response| headers.each { |name, value| response[name] = value } }
      end

      it "streams the body to a file" do
        stub_remote_response(ok_response("Content-Type" => "image/png"), chunks: %w[pn g])

        attachable = described_class.attachable(url_file)
        expect(attachable.read).to eq("png")
        expect(attachable.original_filename).to eq("a.png")
        expect(attachable.content_type).to eq("image/png")
      end

      it "fails when the remote server does not return a success" do
        stub_remote_response(Net::HTTPNotFound.new("1.1", "404", "Not Found"))

        expect { described_class.attachable(url_file) }.to raise_error(ArgumentError, "url responded with 404")
      end

      it "stops reading at the inline limit" do
        allow(Catalyst.config).to receive(:mcp_max_inline_upload_size).and_return(3)
        read = []
        chunks = %w[ab cd ef].each.lazy.map { |chunk| chunk.tap { read << chunk } }
        stub_remote_response(ok_response, chunks:)

        expect { described_class.attachable(url_file) }.to raise_error(ArgumentError, limit_message)
        expect(read).to eq(%w[ab cd])
      end

      it "rejects a declared size over the inline limit without reading the body" do
        allow(Catalyst.config).to receive(:mcp_max_inline_upload_size).and_return(3)
        stub_remote_response(ok_response("Content-Length" => "4")) { raise "body was read" }

        expect { described_class.attachable(url_file) }.to raise_error(ArgumentError, limit_message)
      end

      it "gives up when the whole download takes too long" do
        stub_const("Catalyst::Mcp::Upload::DOWNLOAD_TIMEOUT", 0.05)
        stub_remote_response(ok_response) { sleep 2 }

        expect { described_class.attachable(url_file) }.to raise_error(ArgumentError, "url could not be downloaded")
      end

      it "fails when the connection drops before the whole file arrives" do
        stub_remote_response(ok_response) { raise EOFError }

        expect { described_class.attachable(url_file) }.to raise_error(ArgumentError, "url could not be downloaded")
      end

      it "rejects base64 over the inline limit before decoding" do
        allow(Catalyst.config).to receive(:mcp_max_inline_upload_size).and_return(3)

        expect { described_class.attachable("base64" => "%%%%%%%%", "filename" => "a.png") }.to raise_error(ArgumentError, limit_message)
      end

      it "accepts base64 of exactly the inline limit with a data URL prefix" do
        allow(Catalyst.config).to receive(:mcp_max_inline_upload_size).and_return(3)

        expect(described_class.attachable("base64" => "data:image/png;base64,cG5n", "filename" => "a.png").read).to eq("png")
      end
    end

    it "only accepts a positive byte count as the inline limit" do
      config = Catalyst::Configuration.new

      expect(config.mcp_max_inline_upload_size).to eq(25.megabytes)
      [nil, 0, "25 MB"].each { |value| expect { config.mcp_max_inline_upload_size = value }.to raise_error(ArgumentError) }
    end

    describe "signed uploads" do
      let(:user) { FactoryBot.create(:user) }

      before do
        ActiveStorage::Current.url_options = {host: "www.example.com"}
        Current.user = user
      end

      after do
        ActiveStorage::Current.reset
        Current.reset
      end

      let(:checksum) { Digest::MD5.base64digest("png") }
      let(:request) { described_class.request_upload(filename: "logo.png", content_type: "image/png", byte_size: 3, checksum:) }

      it "returns a direct upload url, headers and a signed_id" do
        expect(request).to include(:upload_url, :upload_headers, :signed_id)
        expect(request[:upload_url]).to start_with("http")
      end

      it "resolves the signed_id to the uploaded blob" do
        ActiveStorage::Blob.find_signed(request[:signed_id], purpose: described_class::SIGNED_ID_PURPOSE).upload_without_unfurling(StringIO.new("png"))

        blob = described_class.attachable("signed_id" => request[:signed_id])
        expect(blob).to be_a(ActiveStorage::Blob)
        expect(blob.filename.to_s).to eq("logo.png")
      end

      it "rejects a signed_id whose bytes were never uploaded" do
        expect { described_class.attachable("signed_id" => request[:signed_id]) }.to raise_error(ArgumentError, "file upload not completed")
      end

      it "rejects a signed_id issued to another user" do
        ActiveStorage::Blob.find_signed(request[:signed_id], purpose: described_class::SIGNED_ID_PURPOSE).upload_without_unfurling(StringIO.new("png"))
        Current.user = FactoryBot.create(:user)

        expect { described_class.attachable("signed_id" => request[:signed_id]) }.to raise_error(ArgumentError, "signed_id was issued to another user")
      end

      it "rejects a tampered or expired signed_id" do
        expect { described_class.attachable("signed_id" => "#{request[:signed_id]}x") }.to raise_error(ArgumentError, "signed_id is not valid or has expired")
      end

      it "rejects requests over the size limit" do
        stub_const("Catalyst::Mcp::Upload::MAX_UPLOAD_BYTES", 2)

        expect { described_class.request_upload(filename: "a.png", byte_size: 3, checksum:) }.to raise_error(ArgumentError, "file exceeds the upload size limit")
      end

      it "rejects a checksum that is not a base64 MD5" do
        expect { described_class.request_upload(filename: "a.png", byte_size: 3, checksum: "abc") }.to raise_error(ArgumentError, "checksum must be the base64 MD5 of the file")
      end
    end
  end
end

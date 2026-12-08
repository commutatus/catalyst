require "rails_helper"

RSpec.describe "MCP OAuth client ID metadata documents", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:base_url) { "http://www.example.com" }
  let(:resource) { "#{base_url}/catalyst/mcp" }
  let(:metadata_url) { "https://claude.ai/oauth/claude-code-client-metadata" }
  let(:redirect_uri) { "http://localhost:51234/callback" }
  let(:metadata) do
    {
      client_id: metadata_url, client_name: "Claude Code", client_uri: "https://claude.ai",
      redirect_uris: ["http://localhost/callback", "http://127.0.0.1/callback"],
      grant_types: %w[authorization_code refresh_token], response_types: ["code"],
      token_endpoint_auth_method: "none"
    }
  end
  let(:user) { FactoryBot.create(:admin_user) }
  let(:code_verifier) { SecureRandom.urlsafe_base64(48) }
  let(:code_challenge) { Base64.urlsafe_encode64(Digest::SHA256.digest(code_verifier), padding: false) }
  let(:authorize_params) do
    {
      client_id: metadata_url, redirect_uri:, response_type: "code", state: "xyz",
      code_challenge:, code_challenge_method: "S256", resource:, scope: "mcp"
    }
  end
  let(:resolved_addresses) { ["160.79.104.10"] }
  let(:http_starts) { [] }
  let(:unreachable_addresses) { [] }

  before do
    allow(Addrinfo).to receive(:getaddrinfo) do
      resolved_addresses.map { |ip| Addrinfo.tcp(ip, 443) }
    end
    serve(metadata.to_json)
  end

  def serve(body, status: 200, content_type: "application/json", headers: {}, chunks: [body])
    response = Net::HTTPResponse::CODE_TO_OBJ.fetch(status.to_s).new("1.1", status.to_s, "")
    response["Content-Type"] = content_type if content_type
    headers.each { |name, value| response[name] = value }
    response.define_singleton_method(:read_body) { |&block| chunks.each(&block) }

    http = instance_double(Net::HTTP)
    allow(http).to receive(:request) { |_request, &block| block.call(response) }
    allow(Net::HTTP).to receive(:start) do |*args, **options, &block|
      raise Errno::ENETUNREACH if unreachable_addresses.include?(options[:ipaddr])

      http_starts << {args:, options:}
      block.call(http)
    end
  end

  def fetch(url = metadata_url) = Catalyst::Oauth::ClientMetadataFetcher.call(url)

  def redirect_params = Rack::Utils.parse_query(URI.parse(response.location).query)

  describe "discovery" do
    it "advertises CIMD alongside public clients and dynamic registration" do
      get "/catalyst/.well-known/oauth-authorization-server"

      expect(response.parsed_body).to include(
        "client_id_metadata_document_supported" => true,
        "token_endpoint_auth_methods_supported" => ["none"],
        "registration_endpoint" => "#{base_url}/catalyst/oauth/register"
      )
    end

    it "stops advertising CIMD when it is turned off" do
      allow(Catalyst.config).to receive(:mcp_oauth_client_metadata_documents).and_return(false)

      get "/catalyst/.well-known/oauth-authorization-server"

      expect(response.parsed_body).not_to have_key("client_id_metadata_document_supported")
    end
  end

  describe "authorization" do
    before { sign_in user }

    it "signs in a CIMD client and issues tokens that work on the MCP endpoint" do
      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Claude Code", "Verified domain: claude.ai")
      expect(response.body).not_to include("Unverified app")

      post "/catalyst/oauth/authorize", params: authorize_params.merge(decision: "approve")
      post "/catalyst/oauth/token", params: {
        grant_type: "authorization_code", code: redirect_params.fetch("code"), redirect_uri:,
        client_id: metadata_url, code_verifier:, resource:
      }

      expect(response).to have_http_status(:ok)
      post "/catalyst/mcp", params: {jsonrpc: "2.0", id: 1, method: "tools/list", params: {}}.to_json,
        headers: {"Content-Type" => "application/json", "Accept" => "application/json, text/event-stream",
                  "Authorization" => "Bearer #{response.parsed_body["access_token"]}"}
      expect(response).to have_http_status(:ok)
      expect(Catalyst::OauthClient.where(client_id: metadata_url).count).to eq(1)
    end

    it "accepts Claude Code's loopback redirect on any port for localhost and 127.0.0.1" do
      ["http://localhost:3118/callback", "http://127.0.0.1:60123/callback"].each do |loopback_uri|
        post "/catalyst/oauth/authorize", params: authorize_params.merge(redirect_uri: loopback_uri, decision: "approve")

        expect(response.location).to start_with("#{loopback_uri}?code=")
      end
    end

    it "keeps one client row per metadata URL across connections" do
      3.times { post "/catalyst/oauth/authorize", params: authorize_params.merge(decision: "approve") }

      expect(Catalyst::OauthClient.count).to eq(1)
      expect(Catalyst::OauthGrant.count).to eq(3)
    end

    it "rejects a redirect URI the document does not declare" do
      get "/catalyst/oauth/authorize", params: authorize_params.merge(redirect_uri: "https://evil.example.com/cb")

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("redirect_uri is not registered")
    end

    it "shows the error page without redirecting when the document's client_id does not match" do
      serve(metadata.merge(client_id: "https://evil.example.com/client").to_json)

      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("client_id must equal the document URL")
      expect(Catalyst::OauthClient.count).to eq(0)
    end

    it "shows the error page when the host resolves to a private address" do
      resolved_addresses.replace(["10.0.0.5"])

      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("private or reserved address")
      expect(Net::HTTP).not_to have_received(:start)
    end

    it "marks a dynamically registered client as unverified, whatever name it claims" do
      client = Catalyst::OauthClient.create!(client_name: "Claude Code (claude.ai)", redirect_uris: ["https://claude.ai/api/mcp/auth_callback"])

      get "/catalyst/oauth/authorize", params: authorize_params.merge(
        client_id: client.client_id, redirect_uri: "https://claude.ai/api/mcp/auth_callback"
      )

      expect(response.body).to include("Unverified app")
      expect(response.body).not_to include("Verified domain")
    end

    it "leaves non-URL client IDs to dynamic registration lookups" do
      client = Catalyst::OauthClient.create!(client_name: "DCR client", redirect_uris: ["https://claude.ai/api/mcp/auth_callback"])

      post "/catalyst/oauth/authorize", params: authorize_params.merge(
        client_id: client.client_id, redirect_uri: "https://claude.ai/api/mcp/auth_callback", decision: "approve"
      )

      expect(response.location).to start_with("https://claude.ai/api/mcp/auth_callback?code=")
      expect(Net::HTTP).not_to have_received(:start)
    end

    it "does not fetch documents when CIMD is turned off" do
      allow(Catalyst.config).to receive(:mcp_oauth_client_metadata_documents).and_return(false)

      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response.body).to include("Unknown client_id")
      expect(Net::HTTP).not_to have_received(:start)
    end
  end

  describe "caching" do
    before { sign_in user }

    it "reuses the stored document until the cache period ends, then refetches it" do
      serve(metadata.to_json, headers: {"Cache-Control" => "public, max-age=600"})
      get "/catalyst/oauth/authorize", params: authorize_params
      client = Catalyst::OauthClient.find_by!(client_id: metadata_url)

      travel 9.minutes
      get "/catalyst/oauth/authorize", params: authorize_params
      expect(http_starts.size).to eq(1)

      serve(metadata.merge(client_name: "Claude Code 2").to_json)
      travel 2.minutes
      get "/catalyst/oauth/authorize", params: authorize_params

      expect(http_starts.size).to eq(2)
      expect(client.reload).to have_attributes(client_name: "Claude Code 2", metadata_fetched_at: be_within(1.second).of(Time.current))
      expect(Catalyst::OauthClient.count).to eq(1)
    end

    it "does not fall back to a stale document when the refetch fails" do
      get "/catalyst/oauth/authorize", params: authorize_params
      serve("", status: 404)
      travel 2.hours

      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("returned HTTP 404")
    end

    it "keeps Cache-Control max-age between five minutes and a day" do
      {"max-age=60" => 5.minutes, "max-age=9999999" => 24.hours, "no-store" => 5.minutes, nil => 1.hour}.each do |header, ttl|
        serve(metadata.to_json, headers: header ? {"Cache-Control" => header} : {})

        expect(fetch.expires_in).to eq(ttl)
      end
    end
  end

  describe Catalyst::Oauth::ClientMetadataFetcher do
    it "returns the client name and redirect URIs" do
      result = fetch

      expect(result).to be_success
      expect(result.metadata).to eq(client_name: "Claude Code", redirect_uris: metadata[:redirect_uris])
    end

    it "connects straight to the checked address with TLS and short timeouts" do
      fetch

      expect(http_starts.sole).to eq(
        args: ["claude.ai", 443, nil],
        options: {
          ipaddr: "160.79.104.10", use_ssl: true, verify_mode: OpenSSL::SSL::VERIFY_PEER, open_timeout: 2,
          ssl_timeout: 2, read_timeout: 3, write_timeout: 3, max_retries: 0
        }
      )
    end

    it "only treats https URLs with a path as metadata URLs" do
      expect(described_class.metadata_url?(metadata_url)).to be(true)
      expect(described_class.metadata_url?("https://claude.ai/")).to be(false)
      expect(described_class.metadata_url?("http://claude.ai/client")).to be(false)
      expect(described_class.metadata_url?(SecureRandom.uuid)).to be(false)
    end

    {
      "http://claude.ai/client" => "must be an https URL",
      "https://claude.ai:8443/client" => "must use the default https port",
      "https://user:pass@claude.ai/client" => "must not contain credentials",
      "https://claude.ai/client#frag" => "must not contain credentials or a fragment",
      "https://claude.ai/a/../client" => "must not contain dot path segments"
    }.each do |url, message|
      it "rejects #{url}" do
        expect(fetch(url).error).to include(message)
        expect(Net::HTTP).not_to have_received(:start)
      end
    end

    [["127.0.0.1"], ["169.254.169.254"], ["192.168.1.1"], ["100.64.0.1"], ["::1"], ["fd00::1"],
      ["::ffff:10.0.0.1"], ["160.79.104.10", "172.16.0.1"]].each do |addresses|
      it "refuses a host that resolves to #{addresses.join(", ")}" do
        resolved_addresses.replace(addresses)

        expect(fetch.error).to include("private or reserved address")
        expect(Net::HTTP).not_to have_received(:start)
      end
    end

    it "falls back to the next address when one can't be reached" do
      resolved_addresses.replace(["2607:6bc0::10", "160.79.104.10"])
      unreachable_addresses << "2607:6bc0::10"

      expect(fetch).to be_success
      expect(http_starts.map { |start| start[:options][:ipaddr] }).to eq(["160.79.104.10"])
    end

    it "fails once every address has been tried" do
      resolved_addresses.replace(["2607:6bc0::10", "160.79.104.10"])
      allow(Net::HTTP).to receive(:start).and_raise(Errno::ECONNREFUSED)

      expect(fetch.error).to include("could not be fetched")
      expect(Net::HTTP).to have_received(:start).twice
    end

    it "allows private and loopback addresses in development" do
      allow(Rails.env).to receive(:development?).and_return(true)
      resolved_addresses.replace(["127.0.0.1"])

      expect(fetch).to be_success
      expect(http_starts.sole[:options][:ipaddr]).to eq("127.0.0.1")
    end

    it "fails when the host cannot be resolved" do
      allow(Addrinfo).to receive(:getaddrinfo).and_raise(SocketError)

      expect(fetch.error).to include("could not be resolved")
    end

    it "does not follow redirects" do
      serve("", status: 302, content_type: nil, headers: {"Location" => "https://169.254.169.254/latest"})

      expect(fetch.error).to include("returned HTTP 302")
      expect(http_starts.size).to eq(1)
    end

    it "rejects a declared Content-Length over 5 KB" do
      serve(metadata.to_json, headers: {"Content-Length" => "6000"})

      expect(fetch.error).to include("larger than 5120 bytes")
    end

    it "stops reading a streamed body over 5 KB" do
      serve(nil, chunks: Array.new(10) { "x" * 1024 })

      expect(fetch.error).to include("larger than 5120 bytes")
    end

    it "requires a JSON content type" do
      serve(metadata.to_json, content_type: "text/html")

      expect(fetch.error).to include("must be served as JSON")
    end

    it "accepts structured JSON media types" do
      serve(metadata.to_json, content_type: "application/client-metadata+json; charset=utf-8")

      expect(fetch).to be_success
    end

    it "rejects a body that is not JSON" do
      serve("<html></html>")

      expect(fetch.error).to include("is not valid JSON")
    end

    it "rejects a client that cannot act as a public client" do
      serve(metadata.merge(token_endpoint_auth_method: "private_key_jwt").to_json)

      expect(fetch.error).to include("does not support the none token endpoint auth method")
    end

    it "rejects a client whose supported methods do not include none" do
      serve(metadata.merge(token_endpoint_auth_methods_supported: ["private_key_jwt"]).to_json)

      expect(fetch.error).to include("does not support the none token endpoint auth method")
    end

    it "accepts a client that offers none alongside other methods" do
      serve(metadata.merge(
        token_endpoint_auth_method: "private_key_jwt",
        token_endpoint_auth_methods_supported: %w[none private_key_jwt],
        jwks_uri: "https://chatgpt.com/oauth/jwks.json"
      ).to_json)

      expect(fetch).to be_success
    end

    it "assumes the none auth method when the document declares neither property" do
      serve(metadata.except(:token_endpoint_auth_method).to_json)

      expect(fetch).to be_success
    end

    it "rejects documents carrying a client secret" do
      serve(metadata.merge(client_secret: "shh").to_json)

      expect(fetch.error).to include("must not contain a client secret")
    end

    it "turns a timeout into a failed result" do
      allow(Net::HTTP).to receive(:start).and_raise(Net::OpenTimeout)

      expect(fetch.error).to include("timed out")
    end
  end
end

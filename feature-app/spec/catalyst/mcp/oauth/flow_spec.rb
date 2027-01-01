require "rails_helper"

RSpec.describe "MCP OAuth", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:base_url) { "http://www.example.com" }
  let(:issuer) { "#{base_url}/catalyst" }
  let(:resource) { "#{issuer}/mcp" }
  let(:redirect_uri) { "https://claude.ai/api/mcp/auth_callback" }
  let(:user) { FactoryBot.create(:admin_user) }
  let(:client) { Catalyst::OauthClient.create!(client_name: "Claude", redirect_uris: [redirect_uri]) }
  let(:code_verifier) { SecureRandom.urlsafe_base64(48) }
  let(:code_challenge) { Base64.urlsafe_encode64(Digest::SHA256.digest(code_verifier), padding: false) }
  let(:authorize_params) do
    {
      client_id: client.client_id, redirect_uri:, response_type: "code", state: "xyz",
      code_challenge:, code_challenge_method: "S256", resource:, scope: "mcp"
    }
  end
  let(:mcp_headers) { {"Content-Type" => "application/json", "Accept" => "application/json, text/event-stream"} }

  def mcp_request(token)
    post "/catalyst/mcp", params: {jsonrpc: "2.0", id: 1, method: "tools/list", params: {}}.to_json,
      headers: mcp_headers.merge("Authorization" => "Bearer #{token}")
  end

  def redirect_params
    Rack::Utils.parse_query(URI.parse(response.location).query)
  end

  def authorize_and_get_code
    sign_in user
    post "/catalyst/oauth/authorize", params: authorize_params.merge(decision: "approve")
    redirect_params.fetch("code")
  end

  def exchange_code(code, **overrides)
    post "/catalyst/oauth/token", params: {
      grant_type: "authorization_code", code:, redirect_uri:, client_id: client.client_id,
      code_verifier:, resource:
    }.merge(overrides)
  end

  describe "discovery" do
    it "challenges unauthenticated MCP requests with the protected resource metadata URL" do
      post "/catalyst/mcp", params: {}.to_json, headers: mcp_headers

      expect(response).to have_http_status(:unauthorized)
      expect(response.headers["WWW-Authenticate"])
        .to eq(%(Bearer resource_metadata="#{issuer}/.well-known/oauth-protected-resource", scope="mcp"))
    end

    it "flags an unknown bearer token as invalid_token" do
      mcp_request("not-a-token")

      expect(response.headers["WWW-Authenticate"]).to include('error="invalid_token"')
    end

    it "serves protected resource metadata under the engine and at the host root" do
      ["/catalyst/.well-known/oauth-protected-resource", "/.well-known/oauth-protected-resource/catalyst/mcp"].each do |path|
        get path

        expect(response.parsed_body).to include("resource" => resource, "authorization_servers" => [issuer])
      end
    end

    it "serves authorization server metadata under the engine and at the RFC 8414 root path" do
      ["/catalyst/.well-known/oauth-authorization-server", "/.well-known/oauth-authorization-server/catalyst"].each do |path|
        get path

        expect(response.parsed_body).to include(
          "issuer" => issuer,
          "authorization_endpoint" => "#{issuer}/oauth/authorize",
          "token_endpoint" => "#{issuer}/oauth/token",
          "registration_endpoint" => "#{issuer}/oauth/register",
          "code_challenge_methods_supported" => ["S256"]
        )
      end
    end

    it "does not answer root discovery for other paths" do
      get "/.well-known/oauth-authorization-server/elsewhere"

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "dynamic client registration" do
    it "registers a public client" do
      post "/catalyst/oauth/register", params: {client_name: "Claude", redirect_uris: [redirect_uri]}.to_json,
        headers: {"Content-Type" => "application/json"}

      expect(response).to have_http_status(:created)
      expect(response.parsed_body).to include("client_name" => "Claude", "redirect_uris" => [redirect_uri],
        "token_endpoint_auth_method" => "none")
      expect(Catalyst::OauthClient.find_by(client_id: response.parsed_body["client_id"])).to be_present
    end

    it "rejects non-https, non-loopback redirect URIs" do
      post "/catalyst/oauth/register", params: {redirect_uris: ["http://evil.example.com/cb"]}.to_json,
        headers: {"Content-Type" => "application/json"}

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body["error"]).to eq("invalid_redirect_uri")
    end
  end

  describe "authorization" do
    it "sends signed-out users to sign in first" do
      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response).to redirect_to("/users/sign_in")
    end

    it "shows the consent screen to a signed-in user" do
      sign_in user
      get "/catalyst/oauth/authorize", params: authorize_params

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Allow access?", "Claude", "claude.ai")
    end

    it "shows an error page instead of redirecting when the redirect URI is not registered" do
      sign_in user
      get "/catalyst/oauth/authorize", params: authorize_params.merge(redirect_uri: "https://evil.example.com/cb")

      expect(response).to have_http_status(:bad_request)
      expect(response.body).to include("redirect_uri is not registered")
    end

    it "redirects errors back to the client when the redirect URI is trusted" do
      sign_in user
      get "/catalyst/oauth/authorize", params: authorize_params.except(:code_challenge)

      expect(response.location).to start_with(redirect_uri)
      expect(redirect_params).to include("error" => "invalid_request", "state" => "xyz")
    end

    it "rejects a resource other than this MCP server" do
      sign_in user
      get "/catalyst/oauth/authorize", params: authorize_params.merge(resource: "https://other.example.com/mcp")

      expect(redirect_params["error"]).to eq("invalid_target")
    end

    it "rejects a cross-site approval request" do
      allow_forgery_protection = ActionController::Base.allow_forgery_protection
      env_config = Rails.application.env_config
      show_exceptions = env_config["action_dispatch.show_exceptions"]
      ActionController::Base.allow_forgery_protection = true
      env_config["action_dispatch.show_exceptions"] = :all
      sign_in user

      # 8.1 rejects the missing token; 8.2's header strategy rejects the cross-site marker.
      post "/catalyst/oauth/authorize", params: authorize_params.merge(decision: "approve"),
        headers: {"Sec-Fetch-Site" => "cross-site"}

      expect(response).to have_http_status(:unprocessable_content)
      expect(Catalyst::OauthGrant.count).to eq(0)
    ensure
      ActionController::Base.allow_forgery_protection = allow_forgery_protection
      env_config["action_dispatch.show_exceptions"] = show_exceptions
    end

    it "returns access_denied when the user denies" do
      sign_in user
      post "/catalyst/oauth/authorize", params: authorize_params.merge(decision: "deny")

      expect(redirect_params).to include("error" => "access_denied", "state" => "xyz")
    end

    it "accepts a loopback redirect on any port for a client registered without one" do
      client.update!(redirect_uris: ["http://localhost/callback"])
      sign_in user
      post "/catalyst/oauth/authorize",
        params: authorize_params.merge(redirect_uri: "http://localhost:51234/callback", decision: "approve")

      expect(response.location).to start_with("http://localhost:51234/callback?code=")
    end
  end

  describe "token exchange" do
    it "issues tokens that authenticate MCP requests as the approving user" do
      exchange_code(authorize_and_get_code)

      expect(response).to have_http_status(:ok)
      expect(response.headers["Cache-Control"]).to include("no-store")
      body = response.parsed_body
      expect(body).to include("token_type" => "Bearer", "expires_in" => 3600, "scope" => "mcp")

      mcp_request(body["access_token"])

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig("result", "tools")).to be_present
    end

    it "rejects a wrong PKCE verifier" do
      exchange_code(authorize_and_get_code, code_verifier: SecureRandom.urlsafe_base64(48))

      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body["error"]).to eq("invalid_grant")
    end

    it "rejects a reused code and revokes the tokens it issued" do
      code = authorize_and_get_code
      exchange_code(code)
      access_token = response.parsed_body["access_token"]

      exchange_code(code)

      expect(response.parsed_body["error"]).to eq("invalid_grant")
      mcp_request(access_token)
      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects an expired code" do
      code = authorize_and_get_code
      travel Catalyst::OauthGrant::CODE_TTL + 1.second

      exchange_code(code)

      expect(response.parsed_body["error"]).to eq("invalid_grant")
    end

    it "rejects an unsupported grant type" do
      post "/catalyst/oauth/token", params: {grant_type: "client_credentials"}

      expect(response.parsed_body["error"]).to eq("unsupported_grant_type")
    end
  end

  describe "refresh" do
    def refresh(refresh_token)
      post "/catalyst/oauth/token",
        params: {grant_type: "refresh_token", refresh_token:, client_id: client.client_id}
    end

    it "rotates the refresh token" do
      exchange_code(authorize_and_get_code)
      first = response.parsed_body

      refresh(first["refresh_token"])

      expect(response).to have_http_status(:ok)
      second = response.parsed_body
      expect(second["refresh_token"]).not_to eq(first["refresh_token"])
      mcp_request(first["access_token"])
      expect(response).to have_http_status(:unauthorized)
      mcp_request(second["access_token"])
      expect(response).to have_http_status(:ok)
    end

    it "revokes the whole authorization when a rotated refresh token is replayed" do
      exchange_code(authorize_and_get_code)
      first = response.parsed_body
      refresh(first["refresh_token"])
      second = response.parsed_body

      refresh(first["refresh_token"])

      expect(response.parsed_body["error"]).to eq("invalid_grant")
      mcp_request(second["access_token"])
      expect(response).to have_http_status(:unauthorized)
    end
  end

  it "rejects an expired access token" do
    exchange_code(authorize_and_get_code)
    access_token = response.parsed_body["access_token"]
    travel Catalyst::OauthToken::ACCESS_TOKEN_TTL + 1.second

    mcp_request(access_token)

    expect(response).to have_http_status(:unauthorized)
  end

  it "revokes a token" do
    exchange_code(authorize_and_get_code)
    access_token = response.parsed_body["access_token"]

    post "/catalyst/oauth/revoke", params: {token: access_token, client_id: client.client_id}

    expect(response).to have_http_status(:ok)
    mcp_request(access_token)
    expect(response).to have_http_status(:unauthorized)
  end

  context "when the user can no longer sign in" do
    def lock_user
      allow_any_instance_of(User).to receive(:active_for_authentication?).and_return(false)
    end

    it "rejects their access token with an invalid_token challenge" do
      exchange_code(authorize_and_get_code)
      access_token = response.parsed_body["access_token"]
      lock_user

      mcp_request(access_token)

      expect(response).to have_http_status(:unauthorized)
      expect(response.headers["WWW-Authenticate"]).to include('error="invalid_token"')
    end

    it "refuses to refresh and revokes the sign-in" do
      exchange_code(authorize_and_get_code)
      refresh_token = response.parsed_body["refresh_token"]
      lock_user

      post "/catalyst/oauth/token",
        params: {grant_type: "refresh_token", refresh_token:, client_id: client.client_id}

      expect(response.parsed_body["error"]).to eq("invalid_grant")
      expect(Catalyst::OauthToken.live).to be_empty
    end

    it "refuses to exchange an authorization code" do
      code = authorize_and_get_code
      lock_user

      exchange_code(code)

      expect(response.parsed_body["error"]).to eq("invalid_grant")
      expect(Catalyst::OauthToken.count).to eq(0)
    end
  end

  {
    "has no role" => {
      revoke: ->(user) {
        user.update_column(:ct_role_id, nil)
        user.reload
      },
      blocked: -> {
        expect(response).to have_http_status(:forbidden)
        expect(response.body).to include("Access not allowed")
      }
    },
    "has no admin panel access" => {
      revoke: ->(_user) { allow_any_instance_of(User).to receive(:can_access_admin_panel?).and_return(false) },
      blocked: -> { expect(response).to redirect_to("/users/sign_in") }
    }
  }.each do |reason, behaviour|
    context "when the user #{reason}" do
      define_method(:revoke_access) { instance_exec(user, &behaviour[:revoke]) }
      define_method(:expect_blocked) { instance_exec(&behaviour[:blocked]) }

      it "is turned away instead of seeing the consent screen" do
        revoke_access
        sign_in user
        get "/catalyst/oauth/authorize", params: authorize_params

        expect_blocked
        expect(response.body).not_to include("Allow access?")
      end

      it "does not issue a grant" do
        revoke_access
        sign_in user
        post "/catalyst/oauth/authorize", params: authorize_params.merge(decision: "approve")

        expect_blocked
        expect(Catalyst::OauthGrant.count).to eq(0)
      end

      it "refuses to exchange an authorization code" do
        code = authorize_and_get_code
        revoke_access
        exchange_code(code)

        expect(response.parsed_body["error"]).to eq("invalid_grant")
      end

      it "stops tokens issued earlier from working or refreshing" do
        exchange_code(authorize_and_get_code)
        tokens = response.parsed_body
        revoke_access

        mcp_request(tokens["access_token"])
        expect(response).to have_http_status(:unauthorized)

        post "/catalyst/oauth/token",
          params: {grant_type: "refresh_token", refresh_token: tokens["refresh_token"], client_id: client.client_id}
        expect(response.parsed_body["error"]).to eq("invalid_grant")
      end
    end
  end

  it "deletes the user's grants and tokens when the user is destroyed" do
    exchange_code(authorize_and_get_code)

    expect { user.destroy! }.to change(Catalyst::OauthGrant, :count).by(-1).and change(Catalyst::OauthToken, :count).by(-1)
  end

  it "keeps accepting personal access tokens" do
    mcp_request(Catalyst::ApiToken.create!(user:, name: "PAT", token_type: :pat).token)

    expect(response).to have_http_status(:ok)
  end
end

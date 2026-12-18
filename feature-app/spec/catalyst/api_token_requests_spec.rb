require "rails_helper"

RSpec.describe "API tokens", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:role) { FactoryBot.create(:ct_role) }
  let(:user) { FactoryBot.create(:user, ct_role: role) }
  let(:other_user) { FactoryBot.create(:admin_user) }
  let(:forged) { {user_id: other_user.id, token: "chosen-by-the-caller", token_digest: Catalyst::ApiToken.digest("chosen-by-the-caller"), token_prefix: "chosen-b", token_type: "access"} }
  let(:mcp_headers) { {"Content-Type" => "application/json", "Accept" => "application/json, text/event-stream"} }

  def mcp_request(token: nil, query: "", body: {})
    headers = token ? mcp_headers.merge("Authorization" => "Bearer #{token}") : mcp_headers
    post "/catalyst/mcp#{query}", params: {jsonrpc: "2.0", id: 1, method: "tools/list", params: {}}.merge(body).to_json, headers:
  end

  describe "managing tokens" do
    before do
      %w[index show new edit].each do |action_name|
        Catalyst::Permission.create!(ct_role: role, ar_model_name: "ApiToken", action_name:, scope_name: "all")
      end
      sign_in user
    end

    it "creates a personal access token for the signed-in user, whatever the request sends" do
      post "/catalyst/api_tokens", params: {api_token: forged.merge(name: "Forged")}

      api_token = Catalyst::ApiToken.find_by!(name: "Forged")
      expect(api_token.user).to eq(user)
      expect(api_token).to be_pat
      expect(Catalyst::ApiToken.find_live_pat("chosen-by-the-caller")).to be_nil
    end

    it "ignores the owner even when the form declares it or the request links to another user" do
      owner_field = Catalyst::Models::FormField.new(:user_id, :hidden, ar_model: Catalyst::ApiToken)
      allow(Catalyst::FormDefinition).to receive(:entities_for).and_wrap_original do |original, *args|
        original.call(*args) + [owner_field]
      end
      post "/catalyst/api_tokens", params: {
        api_token: forged.merge(name: "Linked", associated_class: "User", associated_id: other_user.id),
        associated_class: "User", associated_id: other_user.id
      }

      api_token = Catalyst::ApiToken.find_by!(name: "Linked")
      expect(api_token).to have_attributes(user:, token_type: "pat")

      patch "/catalyst/api_tokens/#{api_token.id}", params: {api_token: forged.merge(name: "Edited")}
      expect(api_token.reload).to have_attributes(user:, token_type: "pat", name: "Edited")
    end

    it "does not change the owner or value of an existing token" do
      api_token = FactoryBot.create(:api_token, user:)
      patch "/catalyst/api_tokens/#{api_token.id}", params: {api_token: forged.merge(name: "Renamed")}

      expect(Catalyst::ApiToken.find_live_pat(api_token.token)).to have_attributes(id: api_token.id, name: "Renamed", user:)
    end

    it "shows the full token once after it is created" do
      post "/catalyst/api_tokens", params: {api_token: {name: "Shown Once"}}
      follow_redirect!

      token = Nokogiri::HTML(response.body).at_css("[data-behaviour='action-alerts-container'] code").text
      expect(Catalyst::ApiToken.find_live_pat(token)).to have_attributes(name: "Shown Once")

      get request.path
      expect(response.body).not_to include(token)
      expect(response.body).to include(token.first(8))
    end

    it "shows the full token when it is created in a drawer" do
      post "/catalyst/api_tokens", params: {api_token: {name: "Drawer"}, ct_drawer: {from_field_id: "x"}},
        headers: {"Accept" => "text/vnd.turbo-stream.html, text/html"}

      token = response.body[/<code[^>]*>(\h{64})<\/code>/, 1]
      expect(Catalyst::ApiToken.find_live_pat(token)).to have_attributes(name: "Drawer")
    end

    it "does not offer the owner as an MCP input" do
      form_input = Catalyst::Mcp::FormInput.for_new_action(Catalyst::Model.find_by(name: "Catalyst::ApiToken"))

      expect(form_input.assignable_names).to contain_exactly("name", "expires_at")
    end
  end

  describe "MCP authentication" do
    let(:api_token) { FactoryBot.create(:api_token, user: other_user) }

    it "accepts a token in the Authorization header" do
      mcp_request(token: api_token.token)

      expect(response).to have_http_status(:ok)
    end

    it "rejects the token of a user who can no longer sign in" do
      allow_any_instance_of(User).to receive(:active_for_authentication?).and_return(false)
      mcp_request(token: api_token.token)

      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a token in the URL or the body" do
      mcp_request(query: "?auth[token]=#{api_token.token}")
      expect(response).to have_http_status(:unauthorized)

      mcp_request(body: {auth: {token: api_token.token}})
      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects the stored digest used as a token" do
      mcp_request(token: api_token.token_digest)

      expect(response).to have_http_status(:unauthorized)
    end
  end
end

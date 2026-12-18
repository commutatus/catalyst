require "rails_helper"

RSpec.describe "Content-Security-Policy", type: :request do
  let(:header_name) { "Content-Security-Policy" }
  let(:report_only_name) { "Content-Security-Policy-Report-Only" }

  def directive(name, header = response.headers[report_only_name])
    header.split("; ").map(&:split).find { |parts| parts.first == name }&.drop(1)
  end

  def nonce
    directive("script-src").filter_map { |source| source[/\A'nonce-(.+)'\z/, 1] }.first
  end

  describe "in report-only mode, the default" do
    {
      "the sign-in page" => "/users/sign_in",
      "the access denied page" => "/catalyst/access-denied",
      "an invalid unsubscribe link" => "/catalyst/email/unsubscribe?token=invalid"
    }.each do |page, path|
      it "is sent on #{page}" do
        get path

        expect(response.headers).to include(report_only_name)
        expect(response.headers).not_to include(header_name)
      end
    end

    it "is sent on admin pages, where the host app replaces Catalyst::ApplicationController" do
      catalyst_sign_in
      get "/catalyst/demo_forms"

      expect(directive("default-src")).to eq(["'self'"])
      expect(directive("object-src")).to eq(["'none'"])
      expect(directive("frame-ancestors")).to eq(["'self'"])
      expect(directive("script-src")).not_to include("'unsafe-inline'", "'unsafe-eval'")
    end

    it "leaves the nonce out of style-src, where it would turn off 'unsafe-inline'" do
      get "/users/sign_in"

      expect(directive("style-src")).to include("'unsafe-inline'")
      expect(directive("style-src").join).not_to include("nonce-")
    end

    it "uses the nonce of the inline scripts and keeps it for the session" do
      get "/users/sign_in"
      first_nonce = nonce
      script_nonces = Nokogiri::HTML(response.body).css("script:not([src])").pluck("nonce").uniq

      expect(first_nonce).to be_present
      expect(script_nonces).to eq([first_nonce])

      get "/users/sign_in"
      expect(nonce).to eq(first_nonce)

      reset!
      get "/users/sign_in"
      expect(nonce).not_to eq(first_nonce)
    end
  end

  it "is enforced in enforce mode" do
    allow(Catalyst.config).to receive(:content_security_policy_mode).and_return(:enforce)
    get "/users/sign_in"

    expect(response.headers).to include(header_name)
    expect(response.headers).not_to include(report_only_name)
  end

  it "is not sent in off mode" do
    allow(Catalyst.config).to receive(:content_security_policy_mode).and_return(:off)
    get "/users/sign_in"

    expect(response.headers).not_to include(header_name)
    expect(response.headers).not_to include(report_only_name)
  end

  it "keeps a policy the host app set itself" do
    host_policy = ActionDispatch::ContentSecurityPolicy.new { |policy| policy.default_src :https }
    allow_any_instance_of(ActionDispatch::Request).to receive(:content_security_policy).and_return(host_policy)
    get "/users/sign_in"

    expect(response.headers[header_name]).to eq("default-src https:")
  end
end

require "rails_helper"

RSpec.describe "Incoming webhooks", type: :request do
  let(:processed) { [] }
  let(:secret) { "signing-secret" }
  let(:body) { {id: "evt_1"}.to_json }

  before { allow(Rails).to receive(:cache).and_return(ActiveSupport::Cache::MemoryStore.new) }

  def define_webhook(&block)
    log = processed
    controller = Class.new(Catalyst::WebhooksController) do
      define_method(:process_webhook) { log << params[:id] }
      private :process_webhook
    end
    stub_const("Catalyst::DemoWebhooksController", controller)
    controller.class_eval(&block) if block
  end

  def deliver(headers = {}, content = body)
    post "/catalyst/webhooks/demo", params: content, headers: {"CONTENT_TYPE" => "application/json"}.merge(headers)
    response.status
  end

  def sign(payload, algorithm: "sha256")
    OpenSSL::HMAC.hexdigest(algorithm, secret, payload)
  end

  describe "a controller without authenticate_webhook" do
    before { define_webhook }

    it "rejects the request and names the controller in the log" do
      allow(Rails.logger).to receive(:warn)

      expect(deliver).to eq(401)
      expect(processed).to be_empty
      expect(Rails.logger).to have_received(:warn).with(/Catalyst::DemoWebhooksController.*authenticate_webhook/)
    end
  end

  it "accepts every request when authenticate_webhook is overridden with an empty method" do
    define_webhook { def authenticate_webhook = nil }

    expect(deliver).to eq(200)
    expect(processed).to eq(["evt_1"])
  end

  describe "verify_basic_auth!" do
    def basic(username, password)
      {"HTTP_AUTHORIZATION" => ActionController::HttpAuthentication::Basic.encode_credentials(username, password)}
    end

    it "accepts only the configured credentials" do
      define_webhook { def authenticate_webhook = verify_basic_auth!(username: "user", password: "pass") }

      expect(deliver).to eq(401)
      expect(deliver(basic("user", "wrong"))).to eq(401)
      expect(deliver(basic("wrong", "pass"))).to eq(401)
      expect(processed).to be_empty
      expect(deliver(basic("user", "pass"))).to eq(200)
      expect(processed).to eq(["evt_1"])
    end

    it "rejects everything when the configured credentials are blank" do
      define_webhook { def authenticate_webhook = verify_basic_auth!(username: nil, password: "") }

      expect(deliver(basic("", ""))).to eq(401)
    end
  end

  describe "verify_hmac_signature!" do
    context "when the provider signs only the body" do
      before do
        define_webhook do
          def authenticate_webhook
            verify_hmac_signature!(secret: "signing-secret", signature: request.headers["X-Signature"])
          end
        end
      end

      it "accepts a valid signature, with or without the algorithm prefix" do
        other = {id: "evt_2"}.to_json

        expect(deliver("X-Signature" => sign(body))).to eq(200)
        expect(deliver({"X-Signature" => "sha256=#{sign(other)}"}, other)).to eq(200)
        expect(processed).to eq(%w[evt_1 evt_2])
      end

      it "rejects a missing signature and one for another body" do
        expect(deliver).to eq(401)
        expect(deliver("X-Signature" => sign("{}"))).to eq(401)
        expect(processed).to be_empty
      end

      it "acknowledges a replay without processing it again" do
        2.times { expect(deliver("X-Signature" => sign(body))).to eq(200) }

        expect(processed).to eq(["evt_1"])
      end
    end

    context "when the provider signs a timestamp" do
      before do
        define_webhook do
          def authenticate_webhook
            verify_hmac_signature!(secret: "signing-secret", signature: request.headers["X-Signature"],
              timestamp: request.headers["X-Timestamp"])
          end
        end
      end

      def signed(time)
        {"X-Timestamp" => time.to_i.to_s, "X-Signature" => sign("#{time.to_i}.#{body}")}
      end

      it "accepts a recent timestamp" do
        expect(deliver(signed(4.minutes.ago))).to eq(200)
      end

      it "rejects an expired, future, missing or altered timestamp" do
        expect(deliver(signed(6.minutes.ago))).to eq(401)
        expect(deliver(signed(6.minutes.from_now))).to eq(401)
        expect(deliver("X-Signature" => sign(body))).to eq(401)
        expect(deliver(signed(1.minute.ago).merge("X-Timestamp" => Time.current.to_i.to_s))).to eq(401)
        expect(processed).to be_empty
      end
    end

    it "supports base64 signatures and other algorithms" do
      define_webhook do
        def authenticate_webhook
          verify_hmac_signature!(secret: "signing-secret", signature: request.headers["X-Signature"],
            algorithm: "sha512", encoding: :base64)
        end
      end

      expect(deliver("X-Signature" => [[sign(body, algorithm: "sha512")].pack("H*")].pack("m0"))).to eq(200)
    end

    it "rejects everything when the configured secret is blank" do
      define_webhook { def authenticate_webhook = verify_hmac_signature!(secret: "", signature: request.headers["X-Signature"]) }

      expect(deliver("X-Signature" => OpenSSL::HMAC.hexdigest("sha256", "", body))).to eq(401)
    end
  end

  describe "alongside the engine's sign-in requirement" do
    include Warden::Test::Helpers

    after { Warden.test_reset! }

    it "accepts an authenticated webhook when no user is signed in" do
      define_webhook do
        def authenticate_webhook = verify_hmac_signature!(secret: "signing-secret", signature: request.headers["X-Signature"])
      end

      get "/catalyst/demo_forms"
      expect(response).to redirect_to("http://www.example.com/users/sign_in")

      expect(deliver("X-Signature" => sign(body))).to eq(200)
      expect(processed).to eq(["evt_1"])
    end

    it "rejects an unauthenticated webhook even when a user is signed in" do
      define_webhook
      login_as(FactoryBot.create(:user), scope: :user)

      expect(deliver).to eq(401)
      expect(processed).to be_empty
    end
  end

  describe "replay protection by event ID" do
    before do
      define_webhook do
        def authenticate_webhook = nil
        def webhook_replay_key = params[:id]
      end
    end

    it "processes each event ID once" do
      deliver
      deliver
      deliver({}, {id: "evt_2"}.to_json)

      expect(processed).to eq(%w[evt_1 evt_2])
    end

    it "processes a retry after a failure", catalyst_errors: :allow do
      attempts = 0
      Catalyst::DemoWebhooksController.define_method(:process_webhook) { raise "boom" if (attempts += 1) == 1 }

      expect(deliver).to eq(500)
      expect(deliver).to eq(200)
      expect(attempts).to eq(2)
    end

    it "still processes webhooks when the cache is unreachable" do
      allow(Rails.cache).to receive(:write).and_return(nil)

      expect(deliver).to eq(200)
      expect(processed).to eq(["evt_1"])
    end
  end

  describe "the built-in Postmark webhook" do
    before do
      allow(Rails.application.credentials).to receive(:dig).and_call_original
      allow(Rails.application.credentials).to receive(:dig).with(:postmark, :webhook_username).and_return("user")
      allow(Rails.application.credentials).to receive(:dig).with(:postmark, :webhook_password).and_return("pass")
      allow(PostmarkWebhookService).to receive(:process)
    end

    it "still accepts its configured credentials" do
      authorization = ActionController::HttpAuthentication::Basic.encode_credentials("user", "pass")
      post "/catalyst/webhooks/postmark", params: {RecordType: "Open"}, headers: {"HTTP_AUTHORIZATION" => authorization}

      expect(response).to have_http_status(:ok)
      expect(PostmarkWebhookService).to have_received(:process)
    end

    it "rejects requests without them" do
      post "/catalyst/webhooks/postmark", params: {RecordType: "Open"}

      expect(response).to have_http_status(:unauthorized)
      expect(PostmarkWebhookService).not_to have_received(:process)
    end
  end
end

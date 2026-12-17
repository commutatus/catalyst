require "rails_helper"

RSpec.describe Catalyst::ApiToken, type: :model do
  let(:user) { FactoryBot.create(:user) }
  let(:jwt_secret) { "test-secret-that-is-long-enough-for-hs256" }

  before do
    allow(Rails.application.credentials).to receive(:dig).and_call_original
    allow(Rails.application.credentials).to receive(:dig).with(:auth, :access_token_secret).and_return(jwt_secret)
  end

  describe "validations" do
    it "is valid with valid attributes" do
      api_token = FactoryBot.build(:api_token, user: user)
      expect(api_token).to be_valid
    end

    it "requires a name for personal access tokens" do
      api_token = FactoryBot.build(:api_token, user: user, name: nil)
      expect(api_token).not_to be_valid
      expect(api_token.errors[:name]).to include("can't be blank")
    end

    it "requires a name for non-pat token types" do
      api_token = FactoryBot.build(:api_token, user: user, name: nil, token_type: :access)
      expect(api_token).not_to be_valid
      expect(api_token.errors[:name]).to include("can't be blank")
    end

    it "limits name to 100 characters" do
      api_token = FactoryBot.build(:api_token, user: user, name: "a" * 101)
      expect(api_token).not_to be_valid
      expect(api_token.errors[:name]).to include("is too long (maximum is 100 characters)")
    end

    it "accepts a name of exactly 100 characters" do
      api_token = FactoryBot.build(:api_token, user: user, name: "a" * 100)
      expect(api_token).to be_valid
    end
  end

  describe "expiry" do
    it "is live when expires_at is in the future" do
      api_token = FactoryBot.create(:api_token, user: user, expires_at: 1.day.from_now)
      expect(api_token.status).to eq("live")
      expect(api_token).to be_live
      expect(api_token).not_to be_expired
    end

    it "is live when expires_at is nil" do
      api_token = FactoryBot.create(:api_token, user: user)
      api_token.update!(expires_at: nil)
      expect(api_token.status).to eq("live")
      expect(api_token).to be_live
    end

    it "is expired once expires_at has passed" do
      api_token = FactoryBot.create(:api_token, user: user, expires_at: 1.hour.ago)
      expect(api_token.status).to eq("expired")
      expect(api_token).to be_expired
      expect(api_token).not_to be_live
    end

    it "is re-enabled by moving expires_at into the future" do
      api_token = FactoryBot.create(:api_token, user: user, expires_at: 1.hour.ago)
      api_token.update!(expires_at: 1.day.from_now)
      expect(api_token.status).to eq("live")
    end
  end

  describe ".live and .expired" do
    let!(:future_token) { FactoryBot.create(:api_token, user: user, expires_at: 1.day.from_now) }
    let!(:no_expiry_token) { FactoryBot.create(:api_token, user: user).tap { |token| token.update!(expires_at: nil) } }
    let!(:past_token) { FactoryBot.create(:api_token, user: user, expires_at: 1.hour.ago) }

    it "returns tokens with a future or missing expiry as live" do
      expect(Catalyst::ApiToken.live).to contain_exactly(future_token, no_expiry_token)
    end

    it "returns tokens whose expiry has passed as expired" do
      expect(Catalyst::ApiToken.expired).to contain_exactly(past_token)
    end
  end

  describe "#token_type_display" do
    it "returns PAT for personal access tokens" do
      api_token = FactoryBot.build(:api_token, user: user, token_type: :pat)
      expect(api_token.token_type_display).to eq("PAT")
    end

    it "returns the titleized type for other token types" do
      api_token = FactoryBot.build(:api_token, user: user, token_type: :access)
      expect(api_token.token_type_display).to eq("Access")
    end
  end

  describe "callbacks" do
    it "generates a token on create and keeps only its digest and prefix" do
      api_token = FactoryBot.create(:api_token, user: user)

      expect(api_token.token).to match(/\A\h{64}\z/)
      expect(api_token.attributes.values).not_to include(api_token.token)
      expect(api_token.token_prefix).to eq(api_token.token.first(8))
      expect(described_class.find(api_token.id).token).to be_nil
    end

    it "does not accept a token chosen by the caller" do
      expect { FactoryBot.build(:api_token, user: user, token: "chosen") }.to raise_error(NoMethodError)
    end
  end

  describe "policy scopes" do
    let(:other_user) { FactoryBot.create(:user) }

    let!(:own_pat) { FactoryBot.create(:api_token, user: user, token_type: :pat) }
    let!(:own_access) { FactoryBot.create(:api_token, user: user, token_type: :access) }
    let!(:other_pat) { FactoryBot.create(:api_token, user: other_user, token_type: :pat) }

    after do
      Current.reset
      Catalyst::Current.reset
    end

    describe ".user_only" do
      it "returns only tokens belonging to the current user" do
        Current.user = user
        expect(Catalyst::ApiToken.user_only).to match_array([own_pat, own_access])
      end
    end

    describe ".pat" do
      it "returns only personal access tokens" do
        expect(Catalyst::ApiToken.pat).to match_array([own_pat, other_pat])
      end
    end

    it "resolves the user_only scope through the index policy scope" do
      role = FactoryBot.create(:ct_role)
      scoped_user = FactoryBot.create(:user, ct_role: role)
      Catalyst::Permission.create!(ct_role: role, ar_model_name: "ApiToken", action_name: "index", scope_name: "user_only")
      Current.user = scoped_user
      Catalyst::Current.user_permissions = role.ct_permissions

      resolved = Catalyst::ApiTokenPolicyIndexScope.new(scoped_user, Catalyst::ApiToken).resolve
      expect(resolved).to match_array(Catalyst::ApiToken.where(user: scoped_user))
    end

    it "resolves the pat scope through the index policy scope" do
      role = FactoryBot.create(:ct_role)
      scoped_user = FactoryBot.create(:user, ct_role: role)
      Catalyst::Permission.create!(ct_role: role, ar_model_name: "ApiToken", action_name: "index", scope_name: "pat")
      Current.user = scoped_user
      Catalyst::Current.user_permissions = role.ct_permissions

      resolved = Catalyst::ApiTokenPolicyIndexScope.new(scoped_user, Catalyst::ApiToken).resolve
      expect(resolved).to match_array([own_pat, other_pat])
    end
  end

  describe ".find_live_pat" do
    it "returns the token record for a valid PAT" do
      api_token = FactoryBot.create(:api_token, user: user)

      expect(described_class.find_live_pat(api_token.token)).to eq(api_token)
    end

    it "accepts PATs without an expiry" do
      api_token = FactoryBot.create(:api_token, user: user)
      api_token.update_column(:expires_at, nil)

      expect(described_class.find_live_pat(api_token.token)).to eq(api_token)
    end

    it "returns nil for blank and unknown tokens" do
      expect(described_class.find_live_pat(nil)).to be_nil
      expect(described_class.find_live_pat("")).to be_nil
      expect(described_class.find_live_pat("missing-token")).to be_nil
    end

    it "returns nil for expired PATs" do
      api_token = FactoryBot.create(:api_token, user: user, expires_at: 1.day.ago)

      expect(described_class.find_live_pat(api_token.token)).to be_nil
    end

    it "ignores non-PAT tokens" do
      api_token = FactoryBot.create(:api_token, user: user, token_type: :access)

      expect(described_class.find_live_pat(api_token.token)).to be_nil
    end
  end

  describe ".verify!" do
    let(:api_token) { FactoryBot.create(:api_token, user: user, token_type: :access) }

    def jwt(payload, algorithm: "HS256")
      JWT.encode(payload, jwt_secret, algorithm)
    end

    it "returns the token record for a valid access token" do
      expect(described_class.verify!(api_token.token)).to eq(api_token)
    end

    it "rejects a token signed with another algorithm" do
      expect { described_class.verify!(jwt({user_id: user.id}, algorithm: "HS512")) }.to raise_error(JWT::IncorrectAlgorithm)
    end

    it "raises for a signed token that was never issued, including one for user 0" do
      [user.id, 0].each do |user_id|
        expect { described_class.verify!(jwt({user_id:})) }.to raise_error(StandardError, "Token not found")
      end
    end

    it "raises when the secret is missing" do
      token = api_token.token
      allow(Rails.application.credentials).to receive(:dig).with(:auth, :access_token_secret).and_return(nil)

      expect { described_class.verify!(token) }.to raise_error(StandardError, /Missing auth.access_token_secret/)
    end
  end

  describe "versioning" do
    it "keeps the token and its digest out of the history" do
      api_token = FactoryBot.create(:api_token, user: user)
      api_token.update!(name: "Renamed Token")

      history = api_token.versions.map { |version| [version.object, version.object_changes].join }.join
      expect(history).not_to include(api_token.token)
      expect(history).not_to include(api_token.token_digest)
    end

    it "is paper trail enabled" do
      expect(Catalyst::ApiToken.new).to respond_to(:versions)
    end

    it "creates a version on create" do
      api_token = FactoryBot.create(:api_token, user: user)
      expect(api_token.versions.count).to eq(1)
      expect(api_token.versions.last.event).to eq("create")
    end

    it "creates a version on update" do
      api_token = FactoryBot.create(:api_token, user: user)
      api_token.update!(name: "Renamed Token")
      expect(api_token.versions.count).to eq(2)
      expect(api_token.versions.last.event).to eq("update")
      expect(api_token.versions.last.object_changes).to include("name")
    end
  end
end

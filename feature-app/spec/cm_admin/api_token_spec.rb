require "rails_helper"

RSpec.describe ApiToken, type: :model do
  let(:user) { FactoryBot.create(:user) }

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

  describe "expiry status" do
    it "reports expired when expires_at has passed even if stored status is live" do
      api_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.hour.ago)
      expect(api_token.status).to eq("expired")
      expect(api_token.expired?).to be true
      expect(api_token.live?).to be false
    end

    it "reports live when expires_at is in the future" do
      api_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.day.from_now)
      expect(api_token.status).to eq("live")
      expect(api_token.live?).to be true
      expect(api_token.expired?).to be false
    end

    it "does not auto-expire when expires_at is nil" do
      api_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: nil)
      expect(api_token.status).to eq("live")
      expect(api_token.live?).to be true
    end

    it "stays expired for manually expired tokens regardless of expires_at" do
      api_token = FactoryBot.create(:api_token, user: user, status: :expired, expires_at: 1.day.from_now)
      expect(api_token.status).to eq("expired")
      expect(api_token.expired?).to be true
      expect(api_token.live?).to be false
    end
  end

  describe "status sync on save" do
    it "revives an expired token when expires_at is extended to the future" do
      api_token = FactoryBot.create(:api_token, user: user, status: :expired, expires_at: 1.hour.ago)
      api_token.update!(expires_at: 1.day.from_now)
      expect(api_token.reload[:status]).to eq("live")
      expect(api_token.live?).to be true
    end

    it "revives an expired token when expires_at is cleared" do
      api_token = FactoryBot.create(:api_token, user: user, status: :expired, expires_at: 1.hour.ago)
      api_token.update!(expires_at: nil)
      expect(api_token.reload[:status]).to eq("live")
    end

    it "persists expired status when a time-expired token is saved" do
      api_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.hour.ago)
      api_token.update!(name: "Still Expired")
      expect(api_token.reload[:status]).to eq("expired")
    end

    it "keeps an expired token expired when expires_at stays in the past" do
      api_token = FactoryBot.create(:api_token, user: user, status: :expired, expires_at: 1.hour.ago)
      api_token.update!(name: "Renamed Token")
      expect(api_token.reload[:status]).to eq("expired")
    end
  end

  describe ".expire_overdue!" do
    it "marks only overdue live tokens as expired" do
      overdue_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.day.from_now)
      overdue_token.update_columns(status: :live, expires_at: 1.hour.ago)
      live_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.day.from_now)
      no_expiry_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: nil)
      already_expired = FactoryBot.create(:api_token, user: user, status: :expired, expires_at: 1.hour.ago)

      expect(ApiToken.expire_overdue!).to eq(1)

      expect(overdue_token.reload[:status]).to eq("expired")
      expect(live_token.reload[:status]).to eq("live")
      expect(no_expiry_token.reload[:status]).to eq("live")
      expect(already_expired.reload[:status]).to eq("expired")
    end
  end

  describe "verify! token lookup" do
    it "excludes time-expired tokens from the live token lookup" do
      expired_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.day.from_now)
      expired_token.update_columns(expires_at: 1.hour.ago)

      lookup = ApiToken.live.where(expires_at: [nil, Time.current..])

      expect(lookup).not_to include(expired_token)
    end

    it "includes live tokens with a future or missing expiry" do
      live_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: 1.day.from_now)
      no_expiry_token = FactoryBot.create(:api_token, user: user, status: :live, expires_at: nil)

      lookup = ApiToken.live.where(expires_at: [nil, Time.current..])

      expect(lookup).to include(live_token, no_expiry_token)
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
    it "generates a token on create" do
      api_token = FactoryBot.create(:api_token, user: user)
      expect(api_token.token).to be_present
    end
  end

  describe "policy scopes" do
    let(:other_user) { FactoryBot.create(:user) }

    let!(:own_pat) { FactoryBot.create(:api_token, user: user, token_type: :pat) }
    let!(:own_access) { FactoryBot.create(:api_token, user: user, token_type: :access) }
    let!(:other_pat) { FactoryBot.create(:api_token, user: other_user, token_type: :pat) }

    after do
      Current.reset
      CmCurrent.reset
    end

    describe ".user_only" do
      it "returns only tokens belonging to the current user" do
        Current.user = user
        expect(ApiToken.user_only).to match_array([own_pat, own_access])
      end
    end

    describe ".pat" do
      it "returns only personal access tokens" do
        expect(ApiToken.pat).to match_array([own_pat, other_pat])
      end
    end

    it "resolves the user_only scope through the index policy scope" do
      role = FactoryBot.create(:cm_role)
      scoped_user = FactoryBot.create(:user, cm_role: role)
      CmPermission.create!(cm_role: role, ar_model_name: "ApiToken", action_name: "index", scope_name: "user_only")
      Current.user = scoped_user
      CmCurrent.user_permissions = role.cm_permissions

      resolved = CmAdmin::ApiTokenPolicyIndexScope.new(scoped_user, ApiToken).resolve
      expect(resolved).to match_array(ApiToken.where(user: scoped_user))
    end

    it "resolves the pat scope through the index policy scope" do
      role = FactoryBot.create(:cm_role)
      scoped_user = FactoryBot.create(:user, cm_role: role)
      CmPermission.create!(cm_role: role, ar_model_name: "ApiToken", action_name: "index", scope_name: "pat")
      Current.user = scoped_user
      CmCurrent.user_permissions = role.cm_permissions

      resolved = CmAdmin::ApiTokenPolicyIndexScope.new(scoped_user, ApiToken).resolve
      expect(resolved).to match_array([own_pat, other_pat])
    end
  end

  describe "versioning" do
    it "is paper trail enabled" do
      expect(ApiToken.new).to respond_to(:versions)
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

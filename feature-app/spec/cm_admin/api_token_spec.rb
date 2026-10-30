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

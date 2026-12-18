require "rails_helper"
require Rails.root.join("db/migrate/20261217100000_hash_api_tokens.rb")

RSpec.describe HashApiTokens do
  let(:connection) { ActiveRecord::Base.connection }
  let(:user) { FactoryBot.create(:user) }
  let(:legacy_token) { SecureRandom.hex(32) }

  # The DDL runs inside the example's transaction, so it is rolled back afterwards.
  before do
    connection.remove_index :api_tokens, :token_digest
    connection.remove_columns :api_tokens, :token_digest, :token_prefix
    connection.add_column :api_tokens, :token, :string
  end

  after { Catalyst::ApiToken.reset_column_information }

  def insert_token(token, expires_at: 1.day.from_now)
    connection.select_value(ActiveRecord::Base.sanitize_sql([<<~SQL, {token:, user_id: user.id, expires_at:}]))
      INSERT INTO api_tokens (token, name, token_type, user_id, expires_at, created_at, updated_at)
      VALUES (:token, 'Legacy', 2, :user_id, :expires_at, now(), now()) RETURNING id
    SQL
  end

  def migrate
    ActiveRecord::Migration.suppress_messages { described_class.new.up }
    Catalyst::ApiToken.reset_column_information
  end

  it "keeps existing tokens working without storing them" do
    id = insert_token(legacy_token)
    migrate

    expect(connection.column_exists?(:api_tokens, :token)).to be(false)
    expect(Catalyst::ApiToken.find_live_pat(legacy_token)).to have_attributes(id:, token_prefix: legacy_token.first(8))
  end

  it "removes token values from the version history" do
    id = insert_token(legacy_token)
    version = PaperTrail::Version.create!(item_type: "Catalyst::ApiToken", item_id: id, event: "update",
      object: {"token" => legacy_token, "name" => "Old"}.to_yaml, object_changes: {"token" => [nil, legacy_token]}.to_yaml)
    migrate

    version.reload
    expect([version.object, version.object_changes].join).not_to include(legacy_token)
    expect(version.object).to include("name: Old")
  end

  it "keeps one row when several hold the same token" do
    insert_token(legacy_token, expires_at: 1.day.ago)
    live_id = insert_token(legacy_token)
    migrate

    expect(Catalyst::ApiToken.find_live_pat(legacy_token).id).to eq(live_id)
  end

  it "can't be reverted" do
    expect { described_class.new.down }.to raise_error(ActiveRecord::IrreversibleMigration)
  end
end

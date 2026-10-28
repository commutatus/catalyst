require "rails_helper"

RSpec.describe CmAdmin::PermissionSet do
  let(:role) { CmRole.create!(name: "Permission Set #{SecureRandom.hex(4)}") }
  let!(:index_permission) do
    role.cm_permissions.create!(ar_model_name: "DemoForm", action_name: "index", scope_name: "all")
  end
  let!(:show_permission) do
    role.cm_permissions.create!(ar_model_name: "DemoForm", action_name: "show", scope_name: "all")
  end
  let(:permission_set) { described_class.new(role.cm_permissions) }

  after { CmCurrent.reset }

  describe "#find_by" do
    it "finds a permission by model and action" do
      permission = permission_set.find_by(ar_model_name: "DemoForm", action_name: "index")

      expect(permission).to be_a(described_class::Permission)
      expect(permission.id).to eq(index_permission.id)
      expect(permission.scope_name).to eq("all")
    end

    it "matches string action names" do
      permission = permission_set.find_by(ar_model_name: "DemoForm", action_name: "show")

      expect(permission.id).to eq(show_permission.id)
    end

    it "returns nil when the model or action is not permitted" do
      expect(permission_set.find_by(ar_model_name: "DemoForm", action_name: "destroy")).to be_nil
      expect(permission_set.find_by(ar_model_name: "User", action_name: "index")).to be_nil
    end

    it "requires the scope to match when one is supplied" do
      expect(permission_set.find_by(ar_model_name: "DemoForm", action_name: "show", scope_name: "all"))
        .to be_present
      expect(permission_set.find_by(ar_model_name: "DemoForm", action_name: "show", scope_name: "delete_all"))
        .to be_nil
    end

    it "does not query the database for repeated lookups" do
      permission_set
      queries = []

      subscriber = lambda do |_name, _start, _finish, _id, payload|
        queries << payload[:sql] if payload[:sql].include?("FROM \"cm_permissions\"")
      end

      ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
        100.times { permission_set.find_by(ar_model_name: "DemoForm", action_name: "index") }
      end

      expect(queries).to be_empty
    end

    it "is immutable" do
      expect(permission_set.to_a).to be_frozen
      expect { permission_set.to_a << :anything }.to raise_error(FrozenError)
    end
  end

  describe "CmCurrent.user_permissions=" do
    it "wraps an ActiveRecord relation in an indexed permission set" do
      CmCurrent.user_permissions = role.cm_permissions

      expect(CmCurrent.user_permissions).to be_a(described_class)
      expect(CmCurrent.user_permissions.find_by(ar_model_name: "DemoForm", action_name: "index").id)
        .to eq(index_permission.id)
    end
  end

  describe ".for_role" do
    around do |example|
      original_cache = Rails.cache
      Rails.cache = ActiveSupport::Cache::MemoryStore.new
      example.run
    ensure
      Rails.cache = original_cache
    end

    it "caches plain permission hashes instead of ActiveRecord objects" do
      permission_set = described_class.for_role(role)

      expect(permission_set.find_by(ar_model_name: "DemoForm", action_name: "index")).to be_present
      cached = Rails.cache.read(described_class.cache_key(role))

      expect(cached).to all(be_a(Hash))
      expect(cached.first.keys).to include(:ar_model_name, :action_name, :scope_name)
    end

    it "invalidates the cache when a permission is written directly in SQL" do
      described_class.for_role(role)
      old_key = described_class.cache_key(role)

      ActiveRecord::Base.connection.execute(<<~SQL)
        INSERT INTO cm_permissions (cm_role_id, ar_model_name, action_name, scope_name, created_at, updated_at)
        VALUES (#{role.id}, 'DemoForm', 'edit', 'all', NOW(), NOW())
      SQL

      expect(described_class.cache_key(role.reload)).not_to eq(old_key)
      expect(described_class.for_role(role).find_by(ar_model_name: "DemoForm", action_name: "edit")).to be_present
    end

    it "invalidates the cache when permissions are truncated" do
      described_class.for_role(role)
      old_key = described_class.cache_key(role)

      ActiveRecord::Base.connection.execute("TRUNCATE cm_permissions")

      expect(described_class.cache_key(role.reload)).not_to eq(old_key)
      expect(described_class.for_role(role)).to be_empty
    end
  end
end

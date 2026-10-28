require "rails_helper"

RSpec.describe "Permission hardening" do
  let(:role) { CmRole.create!(name: "Hardening #{SecureRandom.hex(4)}") }
  let(:model) { CmAdmin::Model.find_by(name: "DemoForm") }

  after { CmCurrent.reset }

  describe CmPermission do
    it "allows the built-in full access scope" do
      permission = role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "index", scope_name: "all")

      expect(permission).to be_valid
    end

    it "allows blank scopes only for hidden create/update permissions" do
      expect(role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "create", scope_name: nil)).to be_valid
      expect(role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "update", scope_name: nil)).to be_valid
      expect(role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "index", scope_name: nil)).not_to be_valid
    end

    it "rejects destructive ActiveRecord methods" do
      %w[delete_all destroy_all update_all insert_all upsert_all delete_by destroy_by touch_all update_columns update_column unscoped find_by_sql].each do |scope|
        permission = role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "index", scope_name: scope)

        expect(permission).not_to be_valid, "expected #{scope} to be rejected"
        expect(permission.errors[:scope_name]).to be_present
      end
    end

    it "rejects scopes that are not declared on the model" do
      permission = role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "index", scope_name: "not_a_scope")

      expect(permission).not_to be_valid
    end

    it "rejects malformed scope names" do
      %w[User::Destroy send public_send File.delete].each do |scope|
        permission = role.cm_permissions.new(ar_model_name: "DemoForm", action_name: "index", scope_name: scope)

        expect(permission).not_to be_valid
      end
    end

    it "validates a whole batch before a bulk write" do
      changes = [
        {cm_role_id: role.id, ar_model_name: "DemoForm", action_name: "show", scope_name: "all"},
        {cm_role_id: role.id, ar_model_name: "DemoForm", action_name: "index", scope_name: "delete_all"}
      ]

      expect { described_class.validate_scopes!(changes) }.to raise_error(ActiveRecord::RecordInvalid)
    end
  end

  describe CmAdmin::Model do
    it "exposes an immutable allowlist" do
      scopes = model.allowed_permission_scopes("index")

      expect(scopes).to include("all")
      expect(scopes).to be_frozen
    end

    it "never includes destructive scopes even if the model declares one" do
      original = model.policy_scopes
      model.policy_scopes([{display_name: "Delete Everything", scope_name: "delete_all"}])

      expect(model.allowed_permission_scopes("index")).not_to include("delete_all")
      expect(model.permission_scope_allowed?("delete_all", "index")).to be(false)
    ensure
      model.policy_scopes(original)
    end
  end

  describe CmAdmin::PermissionScopes do
    it "denies blank, unknown, malformed, and forbidden scopes" do
      [nil, "", "unknown_scope", "delete_all", "User::Destroy"].each do |scope|
        expect(described_class.allowed?(scope, model:, action_name: "index")).to be(false)
      end
    end

    it "resolves a missing permission to none" do
      expect(described_class.resolve(DemoForm, nil, model:, action_name: "index")).to be_empty
    end

    it "never dispatches a forbidden scope" do
      permission = CmPermission.new(ar_model_name: "DemoForm", action_name: "index", scope_name: "delete_all")

      expect(described_class.resolve(DemoForm, permission, model:, action_name: "index")).to be_empty
    end
  end

  describe "generated policy scope" do
    let!(:demo_form) { FactoryBot.create(:demo_form) }

    it "denies a destructive scope instead of deleting records" do
      permission = CmPermission.new(ar_model_name: "DemoForm", action_name: "index", scope_name: "delete_all")
      CmCurrent.user_permissions = CmAdmin::PermissionSet.new([permission])

      result = nil
      expect { result = CmAdmin::DemoFormPolicyIndexScope.new(nil, DemoForm).resolve }
        .not_to change(DemoForm, :count)

      expect(result).to be_empty
    end

    it "denies a blank scope instead of returning every record" do
      permission = CmPermission.new(ar_model_name: "DemoForm", action_name: "index", scope_name: nil)
      CmCurrent.user_permissions = CmAdmin::PermissionSet.new([permission])

      expect(CmAdmin::DemoFormPolicyIndexScope.new(nil, DemoForm).resolve).to be_empty
    end

    it "denies an unknown scope instead of returning every record" do
      permission = CmPermission.new(ar_model_name: "DemoForm", action_name: "index", scope_name: "not_a_scope")
      CmCurrent.user_permissions = CmAdmin::PermissionSet.new([permission])

      expect(CmAdmin::DemoFormPolicyIndexScope.new(nil, DemoForm).resolve).to be_empty
    end

    it "still resolves an allowed scope" do
      permission = CmPermission.new(ar_model_name: "DemoForm", action_name: "index", scope_name: "all")
      CmCurrent.user_permissions = CmAdmin::PermissionSet.new([permission])

      expect(CmAdmin::DemoFormPolicyIndexScope.new(nil, DemoForm).resolve).to include(demo_form)
    end
  end

  describe CmRole do
    it "rejects an invalid scope and rolls back the whole request" do
      role.cm_permissions.create!(ar_model_name: "DemoForm", action_name: "index", scope_name: "all")

      params = {
        "DemoForm" => {
          "index" => {"is_checked" => "1", "scope_name" => "delete_all"},
          "show" => {"is_checked" => "1", "scope_name" => "all"}
        }
      }

      expect { role.update_permissions(params) }.to raise_error(ActiveRecord::RecordInvalid)

      expect(role.reload.cm_permissions.pluck(:action_name, :scope_name)).to eq([["index", "all"]])
    end

    it "creates hidden create/update permissions with the selected scope" do
      role.update_permissions({
        "DemoForm" => {
          "new" => {"is_checked" => "1", "scope_name" => "all"},
          "edit" => {"is_checked" => "1", "scope_name" => "all"}
        }
      })

      expect(role.reload.cm_permissions.pluck(:action_name)).to contain_exactly("new", "create", "edit", "update")
    end

    it "bumps permissions_version through the Postgres trigger" do
      permission = role.cm_permissions.create!(ar_model_name: "DemoForm", action_name: "index", scope_name: "all")

      expect(role.reload.permissions_version).to eq(1)

      permission.update!(action_display_name: "Index")

      expect(role.reload.permissions_version).to eq(2)

      permission.destroy!

      expect(role.reload.permissions_version).to eq(3)
    end
  end
end

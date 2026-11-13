require "rails_helper"

RSpec.describe CmAdmin::Models::FetchConfig do
  let(:searchable_class) do
    Class.new(User) do
      scope :cm_admin_search, ->(search:, cm_role_id: nil, object_class: nil, object_id: nil) {
        records = where("first_name ILIKE :q OR last_name ILIKE :q OR email ILIKE :q", q: "%#{search}%")
        records = records.where(cm_role_id:) if cm_role_id.present?
        records = records.where(id: object_id) if object_id.present?
        records
      }
    end
  end

  let(:config) { described_class.new(model: "FetchUser", scope_name: :cm_admin_search) }

  before { stub_const("FetchUser", searchable_class) }

  describe "#initialize" do
    it "normalizes keys and applies defaults" do
      config = described_class.new("model" => "FetchUser", "scope_name" => "cm_admin_search",
        "dependent_fields" => [:cm_role_id])

      expect(config.model).to eq("FetchUser")
      expect(config.scope_name).to eq("cm_admin_search")
      expect(config.dependent_fields).to eq(["cm_role_id"])
      expect(config.title_method).to eq("cm_display_name")
      expect(config.value_method).to eq("id")
    end

    it "raises when model or scope_name is missing" do
      expect { described_class.new(scope_name: "cm_admin_search") }.to raise_error(KeyError)
      expect { described_class.new(model: "FetchUser") }.to raise_error(KeyError)
    end
  end

  describe ".from_signed" do
    it "restores a config from its signed payload" do
      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        dependent_fields: [:cm_role_id], title_method: :email)

      restored = described_class.from_signed(config.signed_payload)

      expect(restored.model).to eq("FetchUser")
      expect(restored.scope_name).to eq("cm_admin_search")
      expect(restored.dependent_fields).to eq(["cm_role_id"])
      expect(restored.title_method).to eq("email")
    end

    it "returns nil for tampered or missing tokens" do
      expect(described_class.from_signed("tampered-token")).to be_nil
      expect(described_class.from_signed(nil)).to be_nil
    end
  end

  describe "#fetch_results" do
    before { truncate_tables!(:users) }

    it "searches records through the configured scope" do
      alice = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Fetch")
      FactoryBot.create(:admin_user, first_name: "Bob", last_name: "Other")

      expect(config.fetch_results(search: "alice", params: {}).map(&:id)).to eq([alice.id])
    end

    it "passes dependent field values from params to the scope" do
      role = FactoryBot.create(:cm_role, :with_full_permissions)
      matching = FactoryBot.create(:admin_user, first_name: "Alice", cm_role: role)
      FactoryBot.create(:admin_user, first_name: "Alice")

      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        dependent_fields: [:cm_role_id])

      expect(config.fetch_results(search: "alice", params: {"cm_role_id" => role.id}).map(&:id)).to eq([matching.id])
    end

    it "caps results at RESULTS_LIMIT" do
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      expect(config.fetch_results(search: "bulk", params: {}).size).to eq(described_class::RESULTS_LIMIT)
    end

    it "truncates non-relation scope results" do
      searchable_class.scope :cm_admin_search_array, ->(search:) { where("first_name ILIKE ?", "%#{search}%").to_a }
      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search_array)
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      results = config.fetch_results(search: "bulk", params: {})

      expect(results).to be_an(Array)
      expect(results.size).to eq(described_class::RESULTS_LIMIT)
    end
  end

  describe "#option_pairs" do
    it "maps records to [title, value] pairs using the configured methods" do
      user = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Fetch")

      expect(config.option_pairs([user])).to eq([[user.cm_display_name, user.id]])

      custom = described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        title_method: :email, value_method: :cm_role_id)
      expect(custom.option_pairs([user])).to eq([[user.email, user.cm_role_id]])
    end
  end

  describe "#selected_option_pairs" do
    it "returns [] when the selection is blank" do
      expect(config.selected_option_pairs([])).to eq([])
      expect(config.selected_option_pairs(nil)).to eq([])
    end

    it "resolves selected ids to option pairs" do
      user = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Fetch")

      expect(config.selected_option_pairs([user.id.to_s])).to eq([[user.cm_display_name, user.id]])
    end

    it "returns nil when value_method is not a column" do
      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search, value_method: "full_name")

      expect(config.selected_option_pairs([1])).to be_nil
    end
  end

  describe "#with_object" do
    it "binds the config to a record and scopes results to it" do
      alice = FactoryBot.create(:admin_user, first_name: "Alice")
      FactoryBot.create(:admin_user, first_name: "Alice")

      bound = config.with_object(alice)
      restored = described_class.from_signed(bound.signed_payload)

      expect(bound.to_h).to include(object_class: "User", object_id: alice.id)
      expect(restored.fetch_results(search: "", params: {}).map(&:id)).to eq([alice.id])
    end
  end

  describe "filter and form field assignment" do
    it "coerces a hash into a FetchConfig" do
      filter = CmAdmin::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: {model: "FetchUser", scope_name: "cm_admin_search"}})
      field = CmAdmin::Models::FormField.new(:user_id, :single_select,
        fetch_config: {model: "FetchUser", scope_name: "cm_admin_search"})

      expect(filter.fetch_config).to be_a(described_class)
      expect(field.fetch_config).to be_a(described_class)
      expect(field.fetch_config.model).to eq("FetchUser")
    end

    it "keeps an existing FetchConfig instance" do
      filter = CmAdmin::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: config})

      expect(filter.fetch_config).to equal(config)
    end

    it "resolves a proc config lazily with the given context" do
      filter = CmAdmin::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: ->(user) { {model: "FetchUser", scope_name: "cm_admin_search", title_method: user} }})
      field = CmAdmin::Models::FormField.new(:user_id, :single_select,
        fetch_config: ->(record) { {model: "FetchUser", scope_name: "cm_admin_search", value_method: record} })

      expect(filter.fetch_config(:email).title_method).to eq("email")
      expect(field.fetch_config(:slug).value_method).to eq("slug")
    end

    it "returns nil when the proc returns nil" do
      filter = CmAdmin::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: ->(_user) {}})

      expect(filter.fetch_config(double)).to be_nil
    end
  end
end

require "rails_helper"

RSpec.describe Catalyst::Models::FetchConfig do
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
      expect(config.override_search).to be(false)
    end

    it "casts override_search to a boolean" do
      expect(described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        override_search: true).override_search).to be(true)
      expect(described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        override_search: "true").override_search).to be(true)
      expect(described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        override_search: "false").override_search).to be(false)
    end

    it "raises when model is missing" do
      expect { described_class.new(scope_name: "cm_admin_search") }.to raise_error(KeyError)
    end

    it "defaults scope_name to all" do
      expect(described_class.new(model: "FetchUser").scope_name).to eq("all")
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
      expect(restored.override_search).to be(false)
    end

    it "round-trips override_search through the signed payload" do
      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        override_search: true)

      expect(described_class.from_signed(config.signed_payload).override_search).to be(true)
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

      _pagy, results = config.fetch_results(search: "alice", params: {})
      expect(results.map(&:id)).to eq([alice.id])
    end

    it "passes dependent field values from params to the scope" do
      role = FactoryBot.create(:cm_role, :with_full_permissions)
      matching = FactoryBot.create(:admin_user, first_name: "Alice", cm_role: role)
      FactoryBot.create(:admin_user, first_name: "Alice")

      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search,
        dependent_fields: [:cm_role_id])

      _pagy, results = config.fetch_results(search: "alice", params: {"cm_role_id" => role.id})
      expect(results.map(&:id)).to eq([matching.id])
    end

    it "caps results at RESULTS_LIMIT" do
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      _pagy, results = config.fetch_results(search: "bulk", params: {})
      expect(results.size).to eq(described_class::RESULTS_LIMIT)
    end

    it "paginates relation scopes" do
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      pagy, results = config.fetch_results(search: "bulk", params: {}, page: 2)

      expect(pagy.pages).to eq(2)
      expect(results.size).to eq(2)
    end

    it "truncates non-relation scope results without paginating" do
      searchable_class.scope :cm_admin_search_array, ->(search:) { where("first_name ILIKE ?", "%#{search}%").to_a }
      config = described_class.new(model: "FetchUser", scope_name: :cm_admin_search_array)
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      pagy, results = config.fetch_results(search: "bulk", params: {}, page: 2)

      expect(pagy).to be_nil
      expect(results).to be_an(Array)
      expect(results.size).to eq(described_class::RESULTS_LIMIT)
    end

    context "when the scope accepts fewer arguments" do
      it "falls back to calling the scope without arguments" do
        searchable_class.scope :optional_search, ->(search: nil) { where("first_name ILIKE ?", "%#{search}%") }
        config = described_class.new(model: "FetchUser", scope_name: :optional_search,
          dependent_fields: [:cm_role_id])
        alice = FactoryBot.create(:admin_user, first_name: "Alice")

        _pagy, results = config.fetch_results(search: "alice", params: {"cm_role_id" => 1})

        expect(results.map(&:id)).to eq([alice.id])
      end

      it "calls the scope without arguments when it rejects the passed keywords" do
        searchable_class.scope :no_keywords, ->(**nil) { all }
        config = described_class.new(model: "FetchUser", scope_name: :no_keywords,
          dependent_fields: [:cm_role_id])
        alice = FactoryBot.create(:admin_user, first_name: "Alice")
        bob = FactoryBot.create(:admin_user, first_name: "Bob")

        _pagy, results = config.fetch_results(search: "alice", params: {"cm_role_id" => 1})

        expect(results.map(&:id)).to match_array([alice.id, bob.id])
      end

      it "calls no-argument scopes" do
        searchable_class.scope :no_arguments, -> { where.not(first_name: nil) }
        config = described_class.new(model: "FetchUser", scope_name: :no_arguments)
        named = FactoryBot.create(:admin_user, first_name: "Alice")

        _pagy, results = config.fetch_results(search: "alice", params: {})
        expect(results.map(&:id)).to eq([named.id])
      end

      it "hands the keyword hash to positional scopes" do
        searchable_class.scope :positional, ->(args) { where("first_name ILIKE ?", "%#{args[:search]}%") }
        config = described_class.new(model: "FetchUser", scope_name: :positional)
        alice = FactoryBot.create(:admin_user, first_name: "Alice")

        _pagy, results = config.fetch_results(search: "alice", params: {})
        expect(results.map(&:id)).to eq([alice.id])
      end

      it "sends everything to **kwargs scopes" do
        searchable_class.scope :any_kwargs, ->(**args) {
          where("first_name ILIKE :q AND (cm_role_id = :role OR :role = '')",
            q: "%#{args[:search]}%", role: args[:cm_role_id].to_s)
        }
        config = described_class.new(model: "FetchUser", scope_name: :any_kwargs,
          dependent_fields: [:cm_role_id])
        role = FactoryBot.create(:cm_role, :with_full_permissions)
        matching = FactoryBot.create(:admin_user, first_name: "Alice", cm_role: role)
        FactoryBot.create(:admin_user, first_name: "Alice")

        _pagy, results = config.fetch_results(search: "alice", params: {"cm_role_id" => role.id})

        expect(results.map(&:id)).to eq([matching.id])
      end

      it "propagates errors it cannot satisfy" do
        searchable_class.scope :needs_more, ->(search:, other:) { all }
        config = described_class.new(model: "FetchUser", scope_name: :needs_more)

        expect { config.fetch_results(search: "alice", params: {}) }
          .to raise_error(ArgumentError, /missing keywords: :search, :other/)
      end
    end

    context "with cm search" do
      let(:config) { described_class.new(model: "User", scope_name: :cm_admin_fetch_all) }

      before do
        without_partial_double_verification do
          allow(User).to receive(:cm_admin_fetch_all) { |search:, **| User.all }
        end
      end

      it "narrows results through the model's index search filters" do
        alice = FactoryBot.create(:admin_user, first_name: "Aliceinchainz")
        FactoryBot.create(:admin_user, first_name: "Bobsledder")

        _pagy, results = config.fetch_results(search: "aliceinchainz", params: {})
        expect(results.map(&:id)).to eq([alice.id])
      end

      it "matches on index search columns the scope does not handle" do
        user = FactoryBot.create(:admin_user, email: "findme-via-email@example.com")

        _pagy, results = config.fetch_results(search: "findme-via-email", params: {})
        expect(results.map(&:id)).to eq([user.id])
      end

      context "with override_search" do
        let(:config) do
          described_class.new(model: "User", scope_name: :cm_admin_fetch_all, override_search: true)
        end

        it "skips the index search filters" do
          alice = FactoryBot.create(:admin_user, first_name: "Aliceinchainz")
          other = FactoryBot.create(:admin_user, first_name: "Bobsledder")

          _pagy, results = config.fetch_results(search: "aliceinchainz", params: {})
          expect(results.map(&:id)).to match_array([alice.id, other.id])
        end

        it "lets the scope own searching" do
          without_partial_double_verification do
            allow(User).to receive(:cm_admin_fetch_by_first_name) { |search:, **|
              User.where("first_name ILIKE ?", "%#{search}%")
            }
          end
          config = described_class.new(model: "User", scope_name: :cm_admin_fetch_by_first_name,
            override_search: true)
          alice = FactoryBot.create(:admin_user, first_name: "Aliceinchainz")
          FactoryBot.create(:admin_user, email: "aliceinchainz@example.com")

          _pagy, results = config.fetch_results(search: "aliceinchainz", params: {})
          expect(results.map(&:id)).to eq([alice.id])
        end
      end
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
      _pagy, results = restored.fetch_results(search: "", params: {})
      expect(results.map(&:id)).to eq([alice.id])
    end
  end

  describe "filter and form field assignment" do
    it "coerces a hash into a FetchConfig" do
      filter = Catalyst::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: {model: "FetchUser", scope_name: "cm_admin_search"}})
      field = Catalyst::Models::FormField.new(:user_id, :single_select,
        fetch_config: {model: "FetchUser", scope_name: "cm_admin_search"})

      expect(filter.fetch_config).to be_a(described_class)
      expect(field.fetch_config).to be_a(described_class)
      expect(field.fetch_config.model).to eq("FetchUser")
    end

    it "keeps an existing FetchConfig instance" do
      filter = Catalyst::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: config})

      expect(filter.fetch_config).to equal(config)
    end

    it "resolves a proc config lazily with the given context" do
      filter = Catalyst::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: ->(user) { {model: "FetchUser", scope_name: "cm_admin_search", title_method: user} }})
      field = Catalyst::Models::FormField.new(:user_id, :single_select,
        fetch_config: ->(record) { {model: "FetchUser", scope_name: "cm_admin_search", value_method: record} })

      expect(filter.fetch_config(:email).title_method).to eq("email")
      expect(field.fetch_config(:slug).value_method).to eq("slug")
    end

    it "returns nil when the proc returns nil" do
      filter = Catalyst::Models::Filter.new(db_column_name: :user_id, filter_type: :single_select,
        options: {fetch_config: ->(_user) {}})

      expect(filter.fetch_config(double)).to be_nil
    end
  end
end

require "rails_helper"

RSpec.describe "Fetch options", type: :request do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:searchable_class) do
    Class.new(User) do
      scope :catalyst_search, ->(search:, ct_role_id: nil) {
        records = where("first_name ILIKE :q OR last_name ILIKE :q OR email ILIKE :q", q: "%#{search}%")
        records = records.where(ct_role_id:) if ct_role_id.present?
        records
      }
    end
  end

  let(:config) { Catalyst::Models::FetchConfig.new(model: "FetchUser", scope_name: :catalyst_search) }

  before { truncate_tables!(:users) }

  before do
    stub_const("FetchUser", searchable_class)
    login_as(user, scope: :user)
  end

  describe "GET /catalyst/fetch_options" do
    it "returns option pairs matching the search" do
      alice = FactoryBot.create(:admin_user, first_name: "Alice", last_name: "Fetch")
      FactoryBot.create(:admin_user, first_name: "Bob", last_name: "Other")

      get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "alice"}

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq([[alice.ct_display_name, alice.id]])
    end

    it "passes dependent field params to the scope" do
      role = FactoryBot.create(:ct_role, :with_full_permissions)
      matching = FactoryBot.create(:admin_user, first_name: "Alice", ct_role: role)
      FactoryBot.create(:admin_user, first_name: "Alice")
      config = Catalyst::Models::FetchConfig.new(model: "FetchUser", scope_name: :catalyst_search,
        dependent_fields: [:ct_role_id])

      get "/catalyst/fetch_options", params: {config: config.signed_payload, ct_role_id: role.id}

      expect(response.parsed_body).to eq([[matching.ct_display_name, matching.id]])
    end

    it "applies the model's index search filters" do
      without_partial_double_verification do
        allow(User).to receive(:catalyst_fetch_all) { |search:, **| User.all }
      end
      alice = FactoryBot.create(:admin_user, first_name: "Aliceinchainz")
      FactoryBot.create(:admin_user, first_name: "Bobsledder")
      config = Catalyst::Models::FetchConfig.new(model: "User", scope_name: :catalyst_fetch_all)

      get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "aliceinchainz"}

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq([[alice.ct_display_name, alice.id]])
    end

    it "skips cm search when override_search is set" do
      without_partial_double_verification do
        allow(User).to receive(:catalyst_fetch_all) { |search:, **| User.all }
      end
      alice = FactoryBot.create(:admin_user, first_name: "Aliceinchainz")
      other = FactoryBot.create(:admin_user, first_name: "Bobsledder")
      config = Catalyst::Models::FetchConfig.new(model: "User", scope_name: :catalyst_fetch_all,
        override_search: true)

      get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "aliceinchainz"}

      expect(response.parsed_body).to include([alice.ct_display_name, alice.id],
        [other.ct_display_name, other.id])
      expect(response.parsed_body.size).to be > 1
    end

    it "returns the requested page of options" do
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "bulk", page: 2}

      expect(response.parsed_body.size).to eq(2)
    end

    it "does not paginate array scope results" do
      searchable_class.scope :catalyst_search_array, ->(search:) { where("first_name ILIKE ?", "%#{search}%").to_a }
      config = Catalyst::Models::FetchConfig.new(model: "FetchUser", scope_name: :catalyst_search_array)
      FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

      get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "bulk", page: 2}

      expect(response.parsed_body.size).to eq(10)
    end

    describe "table_select response" do
      let(:table) do
        {input_name: "demo_form[user_ids]", value_method: "id",
         columns: [{field: "first_name", header: "First name"}, {field: "email", header: "Email"}]}
      end
      let(:config) do
        Catalyst::Models::FetchConfig.new(model: "FetchUser", scope_name: :catalyst_search).for_table(**table)
      end
      let(:headers) { {"Turbo-Frame" => "demo_form_user_ids_table_select"} }

      def fetch(**params)
        get "/catalyst/fetch_options", params: {config: config.signed_payload, **params}, headers: headers
        Capybara.string(response.body)
      end

      it "renders a page of rows inside the requesting frame with the signed columns and row inputs" do
        alice = FactoryBot.create(:admin_user, first_name: "Alice", email: "alice@example.com")

        html = fetch(search: "alice")

        frame = html.find("turbo-frame#demo_form_user_ids_table_select")
        expect(frame).to have_css("thead th", text: "First name")
        expect(frame).to have_css("tr.body-row", count: 1, text: "alice@example.com")
        expect(frame).to have_css("tbody input[type='checkbox'][name='demo_form[user_ids][]'][value='#{alice.id}']")
      end

      it "renders the embedded pagination bar, paging by the requested per_page" do
        FetchUser.insert_all(11.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

        html = fetch(search: "bulk", per_page: 10)

        expect(html).to have_css("tr.body-row", count: 10)
        expect(html).to have_css("nav.pagination-actions a[href*='page=2'][data-turbo-frame='demo_form_user_ids_table_select']")
        expect(html).to have_no_css("[data-controller='index-preference'], [data-turbo-action='advance']")
        expect(html).to have_css("a.menu-item[href*='per_page=50'][data-turbo-frame='demo_form_user_ids_table_select']",
          visible: :all)
      end

      it "paginates by the host app's DEFAULT_PER_PAGE when no per_page is given" do
        FetchUser.insert_all(25.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

        expect(fetch(search: "bulk")).to have_css("tr.body-row", count: 20)
      end

      it "applies dependent params like the pairs response" do
        role = FactoryBot.create(:ct_role, :with_full_permissions)
        FactoryBot.create(:admin_user, first_name: "Alice", email: "match@example.com", ct_role: role)
        FactoryBot.create(:admin_user, first_name: "Alice", email: "other@example.com")
        config = Catalyst::Models::FetchConfig.new(model: "FetchUser", scope_name: :catalyst_search,
          dependent_fields: [:ct_role_id]).for_table(**table)

        get "/catalyst/fetch_options", params: {config: config.signed_payload, ct_role_id: role.id}, headers: headers

        expect(Capybara.string(response.body)).to have_css("tr.body-row", count: 1, text: "match@example.com")
      end
    end

    describe "turbo frame response" do
      let(:headers) { {"Turbo-Frame" => "ct-combobox-options-1"} }
      let(:frame_params) { {config: config.signed_payload} }

      it "renders the page inside the requesting frame with a lazy frame for the next page" do
        FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

        get "/catalyst/fetch_options", params: frame_params.merge(search: "bulk"), headers: headers

        expect(response.body).to include('<turbo-frame id="ct-combobox-options-1"')
        expect(response.body.scan('class="menu-item').size).to eq(10)
        expect(response.body).to include('id="ct-combobox-options-1-page-2"', 'loading="lazy"', "page=2")
      end

      it "renders the last page inside the requesting frame without a next-page frame" do
        FetchUser.insert_all(12.times.map { |i| {first_name: "Bulk#{i}", email: "bulk#{i}@example.com"} })

        get "/catalyst/fetch_options", params: frame_params.merge(search: "bulk", page: 2),
          headers: {"Turbo-Frame" => "ct-combobox-options-1-page-2"}

        expect(response.body).to include('<turbo-frame id="ct-combobox-options-1-page-2"')
        expect(response.body.scan('class="menu-item').size).to eq(2)
        expect(response.body).not_to include('loading="lazy"')
      end

      it "renders the check icon only for multiple selects" do
        FactoryBot.create(:admin_user, first_name: "Alice")

        get "/catalyst/fetch_options", params: frame_params.merge(search: "alice", multiple: "true"), headers: headers

        expect(response.body).to include("menu-item-check")
      end
    end

    it "returns 404 for a tampered config token" do
      get "/catalyst/fetch_options", params: {config: "tampered-token"}

      expect(response).to have_http_status(:not_found)
    end

    it "returns 404 when the config token is missing" do
      get "/catalyst/fetch_options"

      expect(response).to have_http_status(:not_found)
    end
  end
end

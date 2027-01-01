require "rails_helper"

RSpec.describe "Kanban view", type: :request do
  let!(:draft_form) { FactoryBot.create(:demo_form, status: :draft, name: "Draft form") }
  let!(:published_form) { FactoryBot.create(:demo_form, status: :published, name: "Published form") }
  let(:queries) { [] }

  before { catalyst_sign_in }

  around do |example|
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") { |*, payload| queries << payload[:sql] }
    example.run
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def kanban_columns
    Nokogiri::HTML(response.body).css(".kanban-list .cards").to_h do |cards|
      [cards["data-column-name"], cards.css(".kanban-card, [data-behaviour], a").map(&:text).join(" ")]
    end
  end

  def grouped_queries
    queries.grep(/GROUP BY/i)
  end

  it "groups the board by the column the DSL configured" do
    get "/catalyst/demo_forms", params: {view_type: "kanban"}

    expect(response).to have_http_status(:ok)
    expect(kanban_columns.keys).to eq(DemoForm.statuses.keys)
    expect(response.body).to include("Draft form", "Published form")
    expect(grouped_queries).to all(match(/GROUP BY "demo_forms"\."status"/))
  end

  it "ignores a kanban_column_name holding SQL" do
    get "/catalyst/demo_forms", params: {view_type: "kanban", kanban_column_name: "status, (SELECT 'kanban_probe')"}

    expect(response).to have_http_status(:ok)
    expect(kanban_columns.keys).to eq(DemoForm.statuses.keys)
    expect(queries.join("\n")).not_to include("kanban_probe")
    expect(grouped_queries).to all(match(/GROUP BY "demo_forms"\."status"/))
  end

  it "ignores a kanban_column_name that is not the configured column" do
    get "/catalyst/demo_forms", params: {view_type: "kanban", kanban_column_name: "user_id"}

    expect(response).to have_http_status(:ok)
    expect(kanban_columns.keys).to eq(DemoForm.statuses.keys)
    expect(grouped_queries).to all(match(/GROUP BY "demo_forms"\."status"/))
  end

  it "does not call a class method named by kanban_column_name" do
    expect(DemoForm).not_to receive(:column_names)

    get "/catalyst/demo_forms", params: {view_type: "kanban", kanban_column_name: "column_name"}

    expect(response).to have_http_status(:ok)
  end

  it "loads the next page of one column as a turbo stream" do
    get "/catalyst/demo_forms", params: {view_type: "kanban", kanban_column: "draft", kanban_column_name: "user_id", page: 1},
      headers: {"Accept" => "text/vnd.turbo-stream.html"}

    expect(response).to have_http_status(:ok)
    expect(response.body).to include('target="kanban-cards-draft"', "Draft form")
    expect(grouped_queries).to all(match(/GROUP BY "demo_forms"\."status"/))
  end

  describe "filters" do
    let(:user) { FactoryBot.create(:user) }
    let!(:draft_form) { FactoryBot.create(:demo_form, status: :draft, name: "Draft form", email: "draft@kanban.test", age: 20, created_at: 1.year.ago) }
    let!(:published_form) do
      FactoryBot.create(:demo_form, status: :published, name: "Published form", email: "published@kanban.test", age: 50, user:, created_at: Time.current)
    end

    def get_board(filters, **params)
      get "/catalyst/demo_forms", params: {view_type: "kanban", filters: Catalyst::Utils.encode_filter_params(filters), **params}.compact
    end

    {
      "text" => -> { {string: {email: "published@kanban.test"}} },
      "range" => -> { {string: {email: "kanban.test"}, range: {age: "40 to 60"}} },
      "multi-select" => -> { {string: {email: "kanban.test"}, multi_select: {status: ["published"]}} },
      "single-select" => -> { {single_select: {user_id: user.id}} },
      "date" => -> { {string: {email: "kanban.test"}, date: {created_at: "#{Date.yesterday} to #{Date.tomorrow}"}} }
    }.each do |type, filters|
      it "applies a #{type} filter" do
        get_board(instance_exec(&filters))

        expect(response.body).to include("Published form")
        expect(response.body).not_to include("Draft form")
      end
    end

    it "applies filters when a column loads more cards" do
      get "/catalyst/demo_forms", headers: {"Accept" => "text/vnd.turbo-stream.html"}, params: {
        view_type: "kanban", kanban_column: "draft", page: 1,
        filters: Catalyst::Utils.encode_filter_params(string: {email: "published@kanban.test"})
      }

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Draft form")
    end

    it "applies a default value until the filters are cleared" do
      email_filter = Catalyst::Model.find_by(name: "DemoForm").find_action(:index).filters.find { |filter| filter.db_column_name == :email }
      allow(email_filter).to receive(:default_value).and_return(-> { "published@kanban.test" })

      get_board({search: "form"})
      expect(response.body).to include("Published form")
      expect(response.body).not_to include("Draft form")

      get_board({search: "form"}, clear_filters: true)
      expect(response.body).to include("Published form", "Draft form")
    end
  end

  it "returns 404 for view_type=kanban on an index without a kanban view" do
    get "/catalyst/jobs", params: {view_type: "kanban"}

    expect(response).to have_http_status(:not_found)
  end

  it "caps per_page" do
    FactoryBot.create_list(:demo_form, 3, status: :draft)
    allow_any_instance_of(Catalyst::Actions::Index).to receive(:pagy).and_wrap_original do |original, collection, **vars|
      expect(vars[:items]).to be <= Catalyst::Actions::Helpers::Filtering::KANBAN_MAX_PER_PAGE
      original.call(collection, **vars)
    end

    get "/catalyst/demo_forms", params: {view_type: "kanban", per_page: 1_000_000}

    expect(response).to have_http_status(:ok)
  end

  it "falls back to the default per_page for a non-numeric value" do
    get "/catalyst/demo_forms", params: {view_type: "kanban", per_page: "abc"}

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Draft form")
  end

  it "treats a page below 1 as the first page" do
    get "/catalyst/demo_forms", params: {view_type: "kanban", page: -1}

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Draft form", "Published form")
  end

  context "with a model defined in the spec" do
    let(:ct_model) do
      stub_const("KanbanTestForm", form_class)
      Catalyst.initialize_pending_model(form_class)
      Catalyst::Model.find_by(name: "KanbanTestForm")
    end

    after { Catalyst::Model.delete_entity("KanbanTestForm") }

    def build_form_class(&enum_declaration)
      Class.new(ApplicationRecord) do
        self.table_name = "demo_forms"

        catalyst do
          actions only: []
          index view_type: :kanban do
            kanban_view "status"
            column :name
          end
        end

        class_eval(&enum_declaration) if enum_declaration
      end
    end

    context "when the column is not an enum" do
      let(:form_class) { build_form_class }

      it "fails the boot check, without a query" do
        ct_model
        queries.clear

        expect { Catalyst::Model.validate_kanban_columns! }
          .to raise_error(ArgumentError, 'kanban_view column "status" must be an enum on KanbanTestForm')
        expect(queries).to be_empty
      end

      it "runs the boot check when the app prepares its code" do
        ct_model
        allow(Catalyst).to receive(:apply_deferred_configuration!)

        expect { Rails.application.reloader.prepare! }.to raise_error(ArgumentError, /must be an enum on KanbanTestForm/)
      end
    end

    context "when the enum has a prefix" do
      let(:form_class) { build_form_class { enum :status, {draft: 0, published: 1}, prefix: true } }

      it "passes the boot check and loads each column's records" do
        controller = Struct.new(:params).new(ActionController::Parameters.new)
        controller.instance_variable_set(:@model, ct_model)
        controller.instance_variable_set(:@current_action, ct_model.find_action(:index))
        service = Catalyst::Actions::Index.new(
          action: ct_model.find_action(:index), ar_model: form_class, params: controller.params, controller:
        )

        expect { Catalyst::Model.validate_kanban_columns! }.not_to raise_error
        # The test database can hold seeded forms, so the board only gets this spec's records.
        records = form_class.where(id: [draft_form.id, published_form.id])
        board = service.kanban_filter_by(controller.params, records, is_turbo_stream: true)
        expect(board.data.transform_values { |cards| cards.map(&:id) })
          .to eq("draft" => [draft_form.id], "published" => [published_form.id])
      end
    end
  end
end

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
end

require "rails_helper"

RSpec.describe Catalyst::Models::Views::Base do
  # Referencing the class forces autoload so the model registers with Catalyst.
  let(:blog_post_model) { Catalyst::Model.find_by(name: BlogPost.name) }
  let(:index_action) { blog_post_model.find_action(:index) }
  let(:context) { Catalyst::Models::Views::Context.new }

  describe "the implicit view of an action" do
    it "holds the action's filters, scopes and eager loads" do
      action = Catalyst::Models::Action.new(name: "drafts", scopes: [:draft], eager_load_associations: [:user])

      expect(action.view).to have_attributes(name: "drafts", scopes: [:draft], eager_load_associations: [:user])
      expect(action.filters).to equal(action.view.filters)
    end

    it "shares its columns with the model's available_fields" do
      view = blog_post_model.view_for(index_action)

      expect(view.owner).to equal(blog_post_model)
      expect(view.columns).to equal(blog_post_model.available_fields[:index])
      expect(view.columns).to be_present
    end

    it "sorts with the model's sorts unless it declares its own" do
      expect(blog_post_model.view_for(index_action).sort_columns).to eq(blog_post_model.sort_columns)
    end
  end

  describe "a has_many tab's view" do
    let(:tab_action) do
      Catalyst::Models::Action.new(name: "posts", action_type: :tab, child_records: :blog_posts,
        associated_model_name: "BlogPost")
    end
    let(:view) { blog_post_model.view_for(tab_action) }

    it "lists the associated model and borrows its index filters" do
      expect(view.listed_model).to equal(blog_post_model)
      expect(view.effective_filters).to eq(index_action.filters)
      expect(view.filter_view.action).to equal(index_action)
    end

    it "keeps its own filters when the associated index declares none" do
      allow(blog_post_model.view_for(index_action)).to receive(:filters).and_return([])
      tab_action.filters = [Catalyst::Models::Filter.new(db_column_name: :title, filter_type: :search, options: {})]

      expect(view.effective_filters).to eq(tab_action.filters)
    end
  end

  describe "#load from a relation" do
    let(:view) { blog_post_model.view_for(index_action) }

    it "sorts by the default sort and pages by the context's per_page" do
      result = view.load(params: {}, records: BlogPost.all, context: Catalyst::Models::Views::Context.new(per_page: 5))

      expect(result.rows.to_sql).to include("ORDER BY").and include("LIMIT 5")
      expect(result.pagy.items).to eq(5)
      expect(result.data).to equal(result.rows)
    end

    it "applies the view's scopes" do
      allow(view).to receive(:scopes).and_return([:draft])

      result = view.load(params: {}, records: BlogPost.all, context:)

      expect(result.rows.to_sql).to include(%("blog_posts"."status" = 0))
    end

    it "uses the planner estimate past the count threshold" do
      allow(Catalyst.config).to receive(:count_threshold).and_return(10)
      allow_any_instance_of(ActiveRecord::Relation).to receive(:fast_count).and_return(60_000)

      result = view.load(params: {}, records: BlogPost.all, context:)

      expect(result.pagy.count).to eq(60_000)
      expect(result).to be_estimated_count
    end
  end

  describe "#load from an array" do
    let(:rows) { [{name: "Ada", total: 30}, {name: "Grace", total: 120}, {name: "Linus", total: 75}] }
    let(:view) do
      described_class.new(name: "top_customers", source: -> { rows }, per_page: 2) do
        column :name
        sort column: "total", default: true, default_direction: "desc"
      end
    end

    it "sorts the rows in memory and pages them" do
      result = view.load(params: {}, context:)

      expect(result.rows.pluck(:name)).to eq(%w[Grace Linus])
      expect(result.pagy.count).to eq(3)
    end

    it "sorts by the requested column and direction" do
      result = view.load(params: {sort: {"total" => {"dir" => "asc"}}}, context:)

      expect(result.rows.pluck(:total)).to eq([30, 75])
    end

    it "puts rows without a value last and keeps ties in source order, in both directions" do
      rows.replace([{name: "Ada", total: nil}, {name: "Grace", total: 75}, {name: "Linus", total: 75}, {name: "Ken", total: 10}])
      view.per_page = 10

      expect(view.load(params: {}, context:).rows.pluck(:name)).to eq(%w[Grace Linus Ken Ada])
      expect(view.load(params: {sort: {"total" => {"dir" => "asc"}}}, context:).rows.pluck(:name)).to eq(%w[Ken Grace Linus Ada])
    end

    it "goes back to the first page past the last one" do
      expect(view.load(params: {page: 9}, context:).pagy.page).to eq(1)
    end

    it "refuses SQL filters" do
      view.filter(:name, :search)

      expect { view.load(params: {}, filter_params: {search: "Ada"}, context:) }
        .to raise_error(ArgumentError, /can't be filtered in SQL/)
    end
  end

  describe Catalyst::Models::Table do
    it "is a view sourced from a lambda, sorted by the engine and not exportable" do
      table = described_class.new(:top_customers, "dashboard", source: -> { [{name: "Ada"}] }) { column :name }

      expect(table).to be_a(Catalyst::Models::Views::Base)
      expect(table.load(params: {}).rows).to eq([{name: "Ada"}])
      expect(table).to be_sorts_rows
      expect(table).not_to be_exportable
    end

    it "leaves sorting to the host method when it has no lambda" do
      table = described_class.new(:recent_users, "dashboard")

      expect(table).not_to be_sorts_rows
      expect(table).to be_exportable
    end
  end
end

require "rails_helper"

RSpec.describe Catalyst::DemoFormController, type: :controller do
  include Devise::Test::ControllerHelpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:published_form) { FactoryBot.create(:demo_form, status: :published) }
  let!(:draft_form) { FactoryBot.create(:demo_form, status: :draft) }
  let(:kanban_params) { {use_route: "catalyst/demo_forms", view_type: "kanban"} }

  before { sign_in user }

  describe "GET #index kanban (initial page)" do
    before { get :index, params: kanban_params }

    it "returns OK" do
      expect(response).to have_http_status(:ok)
    end

    it "renders column shells with counts but no card markup" do
      ar_object = assigns(:ar_object)

      expect(ar_object.column_names).to include("draft", "published")
      expect(ar_object.column_count["published"]).to eq(DemoForm.published.count)
      expect(ar_object.column_count["draft"]).to eq(DemoForm.draft.count)
      expect(ar_object.data.values.uniq).to eq([""])
    end
  end

  describe "GET #index kanban (lazy column fetch)" do
    it "returns only the requested column's records as a turbo stream" do
      get :index, params: kanban_params.merge(kanban_column: "published", page: 1), format: :turbo_stream

      ar_object = assigns(:ar_object)
      expect(ar_object.data["published"]).to include(published_form)
      expect(ar_object.data["published"]).not_to include(draft_form)
      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    end

    it "paginates the requested column" do
      get :index, params: kanban_params.merge(kanban_column: "published", page: 1, per_page: 1), format: :turbo_stream
      first_page = assigns(:ar_object).data["published"]
      expect(first_page.size).to eq(1)
      expect(assigns(:ar_object).paging["next_page"]).to be true if DemoForm.published.count > 1

      get :index, params: kanban_params.merge(kanban_column: "published", page: 2, per_page: 1), format: :turbo_stream
      second_page = assigns(:ar_object).data["published"]
      expect(second_page.map(&:id)).not_to include(*first_page.map(&:id))
    end

    it "returns board shells and counts for a turbo stream without kanban_column" do
      get :index, params: kanban_params, format: :turbo_stream

      ar_object = assigns(:ar_object)
      expect(ar_object.data.values.uniq).to eq([""])
      expect(ar_object.column_count["published"]).to eq(DemoForm.published.count)
    end

    it "ignores a kanban_column that is not a defined enum value" do
      expect {
        get :index, params: kanban_params.merge(kanban_column: "destroy_all", page: 1), format: :turbo_stream
      }.not_to change(DemoForm, :count)

      expect(response).to have_http_status(:ok)
    end
  end
end

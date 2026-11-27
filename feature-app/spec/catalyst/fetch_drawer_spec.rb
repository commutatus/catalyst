require "rails_helper"

# BlogPost#blog_category_id uses can_create_new_entity: true, which opens
# BlogCategory's new drawer via fetch_drawer.
RSpec.describe Catalyst::BlogCategoryController, type: :controller do
  include Devise::Test::ControllerHelpers

  render_views

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:blog_category) { FactoryBot.create(:blog_category) }

  before { sign_in user }

  def fetch(extra = {})
    get :fetch_drawer, params: {use_route: "catalyst/blog_categories"}.merge(extra)
  end

  it "renders the new drawer form" do
    fetch(from_field_id: "blog_post_blog_category_id", field_name: "blog_category_id")
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<form")
  end

  it "renders the edit drawer form" do
    fetch(action_name: "edit", ar_object_id: blog_category.id)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("<form")
  end

  it "renders the show drawer" do
    fetch(action_name: "show", ar_object_id: blog_category.id)
    expect(response).to have_http_status(:ok)
  end
end

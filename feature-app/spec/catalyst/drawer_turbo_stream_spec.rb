require "rails_helper"

RSpec.describe "Drawer Turbo Stream responses", type: :request do
  let(:turbo_stream) { {"Accept" => "text/vnd.turbo-stream.html, text/html"} }
  let(:source) { {from_field_id: "blog_post_blog_category_id", field_name: "blog_category_id"} }

  before { catalyst_sign_in }

  it "streams the drawer into the page" do
    get "/catalyst/blog_categories/fetch_drawer", params: source, headers: turbo_stream

    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include('action="update" target="ct-drawer-container"')
    expect(response.body).to include('data-controller="drawer"')
    expect(response.body).to include('name="ct_drawer[from_field_id]"')
  end

  it "closes the drawer, shows a toast and adds the record to the source field" do
    post "/catalyst/blog_categories", params: {blog_category: {name: "Streamed Category"}, ct_drawer: source}, headers: turbo_stream

    category = BlogCategory.find_by!(name: "Streamed Category")
    expect(response.media_type).to eq("text/vnd.turbo-stream.html")
    expect(response.body).to include('action="update" target="ct-flash-container"')
    expect(response.body).to include('action="add_combobox_option"')
    expect(response.body).to include(%(data-value="#{category.id}"))
    expect(response.body).to include('action="remove" target="ct-drawer"')
  end

  it "replaces the drawer form with a fresh one for submit and add another" do
    post "/catalyst/blog_categories",
      params: {blog_category: {name: "Another Category"}, ct_drawer: source, commit_action: "submit_and_add_another"},
      headers: turbo_stream

    expect(response.body).to include('action="update" target="ct-drawer-body"')
    expect(response.body).not_to include('action="remove" target="ct-drawer"')
  end

  it "shows the validation errors in the drawer" do
    post "/catalyst/blog_categories", params: {blog_category: {name: ""}, ct_drawer: source}, headers: turbo_stream

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include('action="replace" target="ct-drawer-errors"')
    expect(response.body).to include("Name can&#39;t be blank")
  end

  it "keeps redirecting forms that are not in a drawer" do
    post "/catalyst/blog_categories", params: {blog_category: {name: "Page Category"}}, headers: turbo_stream

    expect(response).to have_http_status(:redirect)
  end
end

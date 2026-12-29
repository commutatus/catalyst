require "rails_helper"

RSpec.describe "A model without a show page", type: :request do
  let(:model) { Catalyst::Model.find_by(name: "BlogCategory") }

  before do
    catalyst_sign_in
    @available_actions = model.available_actions
    model.available_actions = @available_actions.reject { |action| action.name == "show" }
    Rails.application.reload_routes!
  end

  after do
    model.available_actions = @available_actions
    Rails.application.reload_routes!
  end

  def title = Nokogiri::HTML(response.body).at_css(".entity-header h4").text.strip

  it "titles the list after the model" do
    allow(model.available_actions.find { |action| action.name == "index" }).to receive(:page_title).and_return(nil)
    BlogCategory.create!(name: "Guides")

    get "/catalyst/blog_categories"

    expect(response).to have_http_status(:ok)
    expect(title).to eq("Blog Categories")
    expect(response.body).to include("Guides")
  end

  it "returns to the list after creating a record" do
    post "/catalyst/blog_categories", params: {blog_category: {name: "Guides"}}

    expect(BlogCategory.exists?(name: "Guides")).to be(true)
    expect(response).to redirect_to("/catalyst/blog_categories")
  end

  it "saves and adds another without linking to a show page" do
    post "/catalyst/blog_categories", params: {blog_category: {name: "Guides"}, commit_action: "submit_and_add_another"}

    expect(response).to redirect_to("/catalyst/blog_categories")
    expect(flash.to_h.to_s).to include("Blog Category was created.")
    expect(flash.to_h.to_s).not_to include("View now")
  end

  it "returns to the list after updating a record" do
    category = BlogCategory.create!(name: "Guides")

    patch "/catalyst/blog_categories/#{category.id}", params: {blog_category: {name: "Tutorials"}}

    expect(category.reload.name).to eq("Tutorials")
    expect(response).to redirect_to("/catalyst/blog_categories")
  end

  it "shows calendar events without a link" do
    view = Object.new.extend(Catalyst::RouteHelper, Catalyst::ViewHelpers::CalendarHelper)
    category = BlogCategory.create!(name: "Guides")

    event = view.calendar_events([category], {date_field: :created_at, title: :name}).first

    expect(event).to have_attributes(title: "Guides", url: nil)
  end
end

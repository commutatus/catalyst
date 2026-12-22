require "rails_helper"

RSpec.describe "Columns that share a field name", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:headers) { ["Title", "Author", "Editor"] }

  before do
    FactoryBot.create(:blog_post, :published, title: "Published Post", user: user)
    model = Catalyst::Model.find_by(name: "BlogPost")
    columns = [
      Catalyst::Models::Column.new(:title),
      association_column("Author"),
      association_column("Editor")
    ]
    allow(model).to receive(:available_fields).and_return(model.available_fields.merge("index" => columns))
    allow(Catalyst::Model).to receive(:find_by).and_call_original
    allow(Catalyst::Model).to receive(:find_by).with(name: "BlogPost").and_return(model)
    login_as(user)
  end

  def association_column(header)
    Catalyst::Models::Column.new(:full_name, header:, field_type: :association, association_name: :user, association_type: :belongs_to)
  end

  def shown_columns
    page.all("#columnActionModal .visible-columns-list .column-name", visible: :all).map { |name| name.text(:all).strip }
  end

  it "keep their order when Manage Columns is closed without applying" do
    visit "/catalyst/blog_posts"
    expect(shown_columns).to eq(headers)

    open_dialog("columnActionModal", ".column-btn")
    fill_in "manage-column-search", with: "Title"
    find("#columnActionModal [data-bs-dismiss]", match: :first).click
    # Closing clears the search and restores the columns in the same handler.
    expect(page).to have_field("manage-column-search", with: "", visible: :all)

    expect(shown_columns).to eq(headers)
  end
end

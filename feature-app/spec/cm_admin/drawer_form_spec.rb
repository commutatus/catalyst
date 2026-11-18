require "rails_helper"

# BlogPost#blog_category_id uses can_create_new_entity: true, which renders a
# "New Blog Category" button that opens BlogCategory's form in a drawer. The
# drawer form must submit over AJAX: a full-page submit navigates to the new
# record's show page and loses the parent form's unsaved input.
RSpec.describe "DrawerForm", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before { login_as(user) }

  def open_category_drawer
    find(".drawer-btn", text: "New Blog Category").click
    expect(page).to have_selector("#cm-drawer form")
  end

  def submit_category_form(name)
    within "#cm-drawer" do
      fill_in "blog_category_name", with: name
      find("[data-behaviour='form_submit']").click
    end
    expect(page).to have_css(".toast-body", text: "Blog Category was created")
    expect(page).to have_current_path("/cm_admin/blog_posts/new")
  end

  it "creates the record over AJAX without navigating away" do
    visit "/cm_admin/blog_posts/new"
    open_category_drawer

    expect { submit_category_form("Tech News") }.to change(BlogCategory, :count).by(1)
  end

  it "still submits over AJAX on a repeated submission" do
    visit "/cm_admin/blog_posts/new"
    open_category_drawer
    submit_category_form("Tech News")

    open_category_drawer
    submit_category_form("Product Updates")

    expect(BlogCategory.pluck(:name)).to include("Tech News", "Product Updates")
  end
end

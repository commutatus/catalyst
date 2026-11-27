require "rails_helper"

RSpec.describe "Hidden By Default Columns", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:blog_post) { FactoryBot.create(:blog_post, :published, title: "Published Post", user: user) }

  before do
    login_as(user)
  end

  def open_modal(modal_id, trigger)
    find(trigger).click
    expect(page).to have_css("##{modal_id}[open]")
  end

  def open_manage_columns
    open_modal("columnActionModal", ".column-btn")
  end

  def toggle_manage_column(column_name)
    find("input[data-behaviour='manage-column-checkbox'][value='#{column_name}']").click
  end

  def create_default_view(**attributes)
    Catalyst::PageView.create!(
      owner: user,
      name: "My View",
      ar_model_name: "BlogPost",
      associated_ar_model_name: "",
      is_default: true,
      **attributes
    )
  end

  describe "Default Table Load" do
    before do
      visit "/cm_admin/blog_posts"
    end

    it "does not display the hidden-by-default column header" do
      within("thead") do
        expect(page).not_to have_content("SLUG")
      end
    end

    it "does not display the hidden-by-default column data" do
      expect(page).not_to have_content(blog_post.slug)
    end

    it "renders the hidden-by-default column as hidden cells that can be toggled" do
      expect(page).to have_css("thead th.d-none[data-column-name='slug']", visible: :all)
      expect(page).to have_css("tbody td.d-none[data-column-name='slug']", visible: :all)
    end

    it "keeps columns intended to be visible by default unaffected" do
      within("thead") do
        expect(page).to have_content("ID")
        expect(page).to have_content("TITLE")
        expect(page).to have_content("STATUS")
      end
    end

    it "lists the hidden-by-default column unchecked in the Hidden section of Manage Columns" do
      open_manage_columns

      within("#columnActionModal .hidden-columns-wrapper") do
        expect(page).to have_content("Slug")
        checkbox = find("input[data-behaviour='manage-column-checkbox'][value='slug']", visible: :all)
        expect(checkbox.checked?).to be(false)
      end
    end

    it "does not list the hidden-by-default column in the Shown section" do
      open_manage_columns

      within("#columnActionModal .visible-columns-list") do
        expect(page).not_to have_content("Slug")
      end
    end

    it "excludes the hidden-by-default column from the modal's default visible columns" do
      modal = find("#columnActionModal", visible: :all)
      expect(JSON.parse(modal["data-default-columns"])).not_to include("slug")
      expect(JSON.parse(modal["data-default-hidden-columns"])).to eq(%w[slug])
    end

    it "defaults the saved view's hidden columns to the hidden-by-default columns" do
      open_modal("ctPageViewSaveModal", ".ct-page-view-button__primary")

      hidden_field = find("#ctPageViewSaveModal input[name='ct_page_view[hidden_columns]']", visible: :all)
      expect(JSON.parse(hidden_field.value)).to eq(%w[slug])
      expect(JSON.parse(hidden_field["data-default"])).to eq(%w[slug])
    end
  end

  describe "Enabling a Hidden By Default Column" do
    it "shows the column in the table after enabling it via Manage Columns" do
      visit "/cm_admin/blog_posts"
      open_manage_columns

      within("#columnActionModal") do
        toggle_manage_column("slug")
        click_button "Apply"
      end

      within("thead") do
        expect(page).to have_content("SLUG")
      end
      expect(page).to have_css("thead th[data-column-name='slug']:not(.d-none)")
      expect(page).to have_content(blog_post.slug)
    end

    it "persists the enabled column when the view is saved" do
      visit "/cm_admin/blog_posts"
      open_manage_columns

      within("#columnActionModal") do
        toggle_manage_column("slug")
        click_button "Apply"
      end
      expect(page).not_to have_css("#columnActionModal", visible: true)

      open_modal("ctPageViewSaveModal", ".ct-page-view-button__primary")
      within("#ctPageViewSaveModal") do
        fill_in "ct_page_view[name]", with: "With slug"
        click_button "Save"
      end

      expect(page).to have_css(".ct-page-view-button__name", text: "With slug")

      ct_page_view = Catalyst::PageView.find_by(owner: user, ar_model_name: "BlogPost")
      expect(ct_page_view.visible_columns).to include("slug")
      expect(ct_page_view.hidden_columns).not_to include("slug")

      visit "/cm_admin/blog_posts?current_ct_page_view_id=#{ct_page_view.id}"
      expect(page).to have_css("thead th[data-column-name='slug']:not(.d-none)")
      expect(page).to have_content(blog_post.slug)
    end

    it "persists hiding the column again through the applied view" do
      view = create_default_view(visible_columns: %w[id title slug], hidden_columns: [])
      visit "/cm_admin/blog_posts?current_ct_page_view_id=#{view.id}"
      expect(page).to have_css("thead th[data-column-name='slug']:not(.d-none)")

      open_manage_columns
      within("#columnActionModal") do
        toggle_manage_column("slug")
        click_button "Apply"
      end

      within("thead") do
        expect(page).not_to have_content("SLUG")
      end
      eventually do
        expect(view.reload.visible_columns).not_to include("slug")
        expect(view.reload.hidden_columns).to include("slug")
      end
    end
  end

  describe "Reset To Default" do
    it "restores the hidden-by-default state after the column was enabled" do
      visit "/cm_admin/blog_posts"
      open_manage_columns

      within("#columnActionModal") do
        toggle_manage_column("slug")
        click_button "Apply"
      end
      expect(page).to have_css("thead th[data-column-name='slug']:not(.d-none)")

      open_manage_columns
      within("#columnActionModal") do
        click_button "Reset to default"
      end

      expect(page).to have_current_path(/per_page=20/)
      expect(page).to have_css("thead th.d-none[data-column-name='slug']", visible: :all)
      within("thead") do
        expect(page).not_to have_content("SLUG")
      end
    end
  end

  describe "Saved Views" do
    it "keeps hidden-by-default columns hidden when a saved view does not mention them" do
      create_default_view(visible_columns: %w[id title], hidden_columns: [])
      visit "/cm_admin/blog_posts"

      within("thead") do
        expect(page).to have_content("ID")
        expect(page).to have_content("TITLE")
        expect(page).not_to have_content("SLUG")
      end
    end

    it "shows the column when the saved view includes it as visible" do
      create_default_view(visible_columns: %w[id title slug], hidden_columns: [])
      visit "/cm_admin/blog_posts"

      within("thead") do
        expect(page).to have_content("SLUG")
      end
      expect(page).to have_content(blog_post.slug)
    end

    it "keeps the column hidden when the saved view lists it as hidden" do
      create_default_view(visible_columns: %w[id title], hidden_columns: %w[slug])
      visit "/cm_admin/blog_posts"

      within("thead") do
        expect(page).not_to have_content("SLUG")
      end
    end
  end

  describe "Client Side View State" do
    it "applies seeded client-side column state over the server defaults" do
      visit "/cm_admin/blog_posts"
      seed_index_view_state(visible: %w[id title slug], hidden: [])
      visit "/cm_admin/blog_posts"

      within("thead") do
        expect(page).to have_content("SLUG")
      end
    end
  end

  describe "Saved Views Button Label" do
    it "shows the Saved Views label when no column changes were made" do
      Catalyst::PageView.create!(
        owner: user,
        name: "Other View",
        ar_model_name: "BlogPost",
        associated_ar_model_name: "",
        is_default: false,
        visible_columns: %w[id title]
      )
      visit "/cm_admin/blog_posts"

      expect(page).to have_css(".ct-page-view-button__label", text: "Saved Views")
    end
  end
end

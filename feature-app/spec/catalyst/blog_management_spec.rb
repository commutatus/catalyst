require "rails_helper"

RSpec.describe "Blog Management", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:blog_category) { FactoryBot.create(:blog_category, name: "Product Updates") }

  before do
    login_as(user)
  end

  describe "blog categories" do
    it "lists categories" do
      visit "/catalyst/blog_categories"

      expect(page).to have_content("Blog Categories")
      expect(page).to have_content("Product Updates")
    end

    it "creates a category from the admin form" do
      visit "/catalyst/blog_categories/new"

      fill_in "blog_category_name", with: "Release Notes"
      click_button "Submit"

      expect(page).to have_content("Release Notes")
      expect(BlogCategory.find_by!(name: "Release Notes").slug).to eq("release-notes")
    end

    it "shows category details" do
      visit "/catalyst/blog_categories/#{blog_category.id}"

      expect(page).to have_content("Blog Category details")
      expect(page).to have_content("Product Updates")
      expect(page).to have_content(blog_category.slug)
    end
  end

  describe "blog category drawer" do
    it "marks the submit button busy while the drawer form is submitting" do
      visit "/catalyst/blog_posts/new"

      find(".drawer-btn", text: "New Blog Category").click
      expect(page).to have_selector("dialog.drawer form")

      within "dialog.drawer" do
        fill_in "blog_category_name", with: "Loading Category"
      end

      page.execute_script(<<~JS)
        window.drawerSubmitState = null;
        document.addEventListener("turbo:before-fetch-response", () => {
          const drawer = document.querySelector("dialog.drawer");
          const submit = drawer.querySelector('[data-behaviour="form_submit"]');
          const loadingLabel = submit.querySelector(".btn-loading-label");
          window.drawerSubmitState = {
            busy: submit.getAttribute("aria-busy"),
            ariaDisabled: submit.getAttribute("aria-disabled"),
            spinnerVisible: getComputedStyle(submit.querySelector(".btn-spinner")).display !== "none",
            loadingText: loadingLabel.checkVisibility() ? loadingLabel.textContent.trim() : null
          };
        }, { once: true });
      JS

      within "dialog.drawer" do
        click_button "Submit"
      end

      eventually do
        expect(page.evaluate_script("window.drawerSubmitState")).to include(
          "busy" => "true",
          "ariaDisabled" => "true",
          "spinnerVisible" => true,
          "loadingText" => "Submitting..."
        )
      end
      expect(BlogCategory.exists?(name: "Loading Category")).to be(true)
    end

    it "keeps the drawer open with a fresh form after submit and add another" do
      visit "/catalyst/blog_posts/new"
      form_page_url = page.current_url

      find(".drawer-btn", text: "New Blog Category").click
      expect(page).to have_selector("dialog.drawer form")

      within "dialog.drawer" do
        fill_in "blog_category_name", with: "First Drawer Category"
        find(".menu-toggle-split").click
        click_button "Submit and add another"
      end

      expect(page).to have_field("blog_category_name", with: "")
      expect(page).to have_selector("dialog.drawer[open]")
      expect(page.current_url).to eq(form_page_url)
      eventually { expect(BlogCategory.exists?(name: "First Drawer Category")).to be(true) }

      within "dialog.drawer" do
        fill_in "blog_category_name", with: "Second Drawer Category"
        click_button "Submit"
      end

      expect(page).to have_no_selector("dialog.drawer[open]")
      expect(page.current_url).to eq(form_page_url)
      eventually { expect(BlogCategory.exists?(name: "Second Drawer Category")).to be(true) }
    end

    it "selects the created category in the field the drawer was opened from" do
      visit "/catalyst/blog_posts/new"

      find(".drawer-btn", text: "New Blog Category").click
      within "dialog.drawer" do
        fill_in "blog_category_name", with: "Drawer Selected Category"
        click_button "Submit"
      end

      expect(page).to have_no_selector("dialog.drawer")
      expect(page).to have_css(".toast-body", text: "Blog Category was created.")
      category = BlogCategory.find_by!(name: "Drawer Selected Category")
      expect(find("input[name='blog_post[blog_category_id]']", visible: :all).value).to eq(category.id.to_s)
    end
  end

  describe "blog posts" do
    let!(:author) { FactoryBot.create(:user, first_name: "Amy", last_name: "Writer") }
    let!(:draft_post) do
      FactoryBot.create(:blog_post, title: "Draft Post", user: author, blog_category:,
        description: "Post still in draft")
    end
    let!(:published_post) do
      FactoryBot.create(:blog_post, :published, title: "Published Post", user: author,
        blog_category:, description: "Post already live")
    end
    let!(:archived_post) do
      FactoryBot.create(:blog_post, :archived, title: "Archived Post", user: author, blog_category:)
    end

    it "lists posts with their title and status" do
      visit "/catalyst/blog_posts"

      expect(page).to have_content("Blog Posts")
      expect(page).to have_content("Draft Post")
      expect(page).to have_content("DRAFT")
      expect(page).to have_content("PUBLISHED")
    end

    it "shows post details with a preview link" do
      visit "/catalyst/blog_posts/#{published_post.id}"

      expect(page).to have_content("Blog Post details")
      expect(page).to have_content("Published Post")
      expect(page).to have_content(published_post.slug)
      expect(page).to have_content("Product Updates")
      expect(page).to have_content("Preview")
    end

    it "renders the post on the preview page" do
      visit "/catalyst/blog_posts/#{published_post.id}/preview"

      expect(page).to have_content("Published Post")
      expect(page).to have_content("Product Updates")
      expect(page).to have_content("Post already live")
      expect(page).to have_content("Published on:")
    end

    it "creates a post from the admin form" do
      visit "/catalyst/blog_posts/new"

      fill_in "blog_post_title", with: "Fresh Post Title"
      fill_in "blog_post_description", with: "A brand new post"
      select_combobox_option "Product Updates", "input[name='blog_post[blog_category_id]']"
      click_button "Submit"

      expect(page).to have_content("Fresh Post Title")
      expect(BlogPost.find_by!(title: "Fresh Post Title").blog_category).to eq(blog_category)
    end

    it "sets up the comboboxes of a form re-rendered after a failed save" do
      visit "/catalyst/blog_posts/new"

      fill_in "blog_post_title", with: "Published Post"
      fill_in "blog_post_description", with: "Duplicate title"
      select_combobox_option "Product Updates", "input[name='blog_post[blog_category_id]']"
      click_button "Submit"

      expect(page).to have_content("Title has already been taken")
      combobox_ready = "bootstrap.Combobox.getInstance(document.querySelector('[data-bs-toggle=\"combobox\"]')) !== null"
      eventually { expect(page.evaluate_script(combobox_ready)).to be(true) }

      fill_in "blog_post_title", with: "Unique Post Title"
      click_button "Submit"

      expect(page).to have_content("Unique Post Title")
      expect(BlogPost.find_by!(title: "Unique Post Title").blog_category).to eq(blog_category)
    end

    it "searches posts by title" do
      visit "/catalyst/blog_posts"

      search_index_for("Draft Post")

      expect(page).to have_content("Draft Post")
      expect(page).not_to have_content("Published Post")
    end

    it "publishes a draft post from the row action" do
      visit "/catalyst/blog_posts"

      draft_row = all("tbody tr").find { |row| row.text.include?("Draft Post") }
      draft_row.hover
      draft_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Publish").click

      expect(page).to have_content("Publish Post")
      set_datepicker_date("blog_post_published_at", "2026-10-20")
      within("dialog[open]") { click_button "Publish" }

      eventually { expect(draft_post.reload).to be_published }
      expect(draft_post.published_at.to_date).to eq(Date.new(2026, 10, 20))
    end

    it "hides the publish action for non-draft posts" do
      visit "/catalyst/blog_posts"

      published_row = all("tbody tr").find { |row| row.text.include?("Published Post") }
      published_row.hover
      published_row.find(".btn-ghost[data-bs-toggle='menu']").click

      expect(page).not_to have_selector(".popup-option", text: "Publish")
    end

    it "archives a post" do
      visit "/catalyst/blog_posts"

      published_row = all("tbody tr").find { |row| row.text.include?("Published Post") }
      published_row.hover
      published_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Archive").click

      expect(page).to have_content("Archiving this blog post will remove it from public view")
      within("dialog[open]") { click_button "Archive" }

      eventually { expect(published_post.reload).to be_archived }
    end

    it "moves an archived post back to draft" do
      visit "/catalyst/blog_posts"

      archived_row = all("tbody tr").find { |row| row.text.include?("Archived Post") }
      archived_row.hover
      archived_row.find(".btn-ghost[data-bs-toggle='menu']").click
      find(".popup-option", text: "Move to Draft").click

      expect(page).to have_content("Moving it to Draft will allow it to go through")
      click_button "Move to Draft"

      eventually { expect(archived_post.reload).to be_draft }
    end
  end
end

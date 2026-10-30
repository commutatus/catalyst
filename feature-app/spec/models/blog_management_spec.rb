require "rails_helper"

RSpec.describe "Blog management models" do
  describe BlogCategory do
    it "requires a name" do
      category = FactoryBot.build(:blog_category, name: nil)

      expect(category).not_to be_valid
      expect(category.errors[:name]).to be_present
    end

    it "sets a parameterized slug from the name" do
      category = FactoryBot.create(:blog_category, name: "Engineering Updates")

      expect(category.slug).to eq("engineering-updates")
    end

    it "appends the id when the slug is already taken" do
      FactoryBot.create(:blog_category, name: "News")
      duplicate = FactoryBot.create(:blog_category, name: "News")

      expect(duplicate.slug).to eq("news-#{duplicate.id}")
    end

    it "delegates color_name to the linked color constant" do
      color = FactoryBot.create(:constant, :color, name: "Teal")
      category = FactoryBot.create(:blog_category, color:)

      expect(category.color_name).to eq("Teal")
      expect(FactoryBot.build(:blog_category).color_name).to be_nil
    end
  end

  describe BlogPost do
    it "requires a unique, case-insensitive title" do
      FactoryBot.create(:blog_post, title: "Launch Notes")
      duplicate = FactoryBot.build(:blog_post, title: "launch notes")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:title]).to be_present
    end

    it "generates a slug from the title" do
      post = FactoryBot.create(:blog_post, title: "Hello Admin World")

      expect(post.slug).to eq("hello-admin-world")
    end

    it "assigns the signed-in user when created without an author" do
      user = FactoryBot.create(:user)
      Current.user = user
      post = FactoryBot.build(:blog_post, user: nil)

      expect(post).to be_valid
      expect(post.user).to eq(user)
    end

    it "publishes with the selected publish date" do
      post = FactoryBot.create(:blog_post)

      post.publish(published_at: Time.zone.local(2026, 10, 20))

      expect(post).to be_published
      expect(post.published_at).to eq(Time.zone.local(2026, 10, 20))
    end

    it "archives and moves back to draft" do
      post = FactoryBot.create(:blog_post, :published)

      post.archive

      expect(post).to be_archived
      expect(post.archived_at).to be_present

      post.move_to_draft

      expect(post).to be_draft
      expect(post.archived_at).to be_nil
    end

    it "keeps only one featured published post" do
      first = FactoryBot.create(:blog_post, :published, is_featured: true)
      second = FactoryBot.create(:blog_post, is_featured: true)

      second.publish

      expect(first.reload.is_featured).to be false
      expect(second.reload.is_featured).to be true
    end

    it "filters posts by the featured flag" do
      featured = FactoryBot.create(:blog_post, :published, is_featured: true)
      regular = FactoryBot.create(:blog_post, :published)

      expect(BlogPost.featured_filter(true)).to contain_exactly(featured)
      expect(BlogPost.featured_filter(false)).to contain_exactly(regular)
    end
  end
end

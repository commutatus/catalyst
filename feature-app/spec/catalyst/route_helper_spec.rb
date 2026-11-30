require "rails_helper"

RSpec.describe Catalyst::RouteHelper do
  let(:blog_post) { BlogPost.new(id: 42) }
  let(:url_helpers) { Catalyst::Engine.routes.url_helpers }

  describe ".ct_path" do
    it "builds the route for a Catalyst::Model" do
      ct_model = Catalyst::Model.find_by(name: "BlogPost")

      expect(described_class.ct_path(:index, ct_model)).to eq(url_helpers.ct_index_blog_post_path)
    end

    it "builds the route for an ActiveRecord class" do
      expect(described_class.ct_path(:show, BlogPost, 42)).to eq(url_helpers.ct_show_blog_post_path(42))
    end

    it "builds the route for an ActiveRecord record" do
      expect(described_class.ct_path(:edit, blog_post, blog_post)).to eq(url_helpers.ct_edit_blog_post_path(42))
    end

    it "builds the route for a route segment and passes query params through" do
      expect(described_class.ct_path("index", "blog_post", view_type: "kanban"))
        .to eq(url_helpers.ct_index_blog_post_path(view_type: "kanban"))
    end
  end

  describe "#ct_path" do
    it "uses the catalyst route proxy when one is available" do
      routes = double(ct_show_blog_post_path: "/proxied/blog_posts/42")
      helper = Class.new {
        include Catalyst::RouteHelper

        define_method(:catalyst) { routes }
      }.new

      expect(helper.ct_path(:show, blog_post, 42)).to eq("/proxied/blog_posts/42")
    end
  end
end

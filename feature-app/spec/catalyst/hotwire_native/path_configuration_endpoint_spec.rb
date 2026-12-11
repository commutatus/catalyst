require "rails_helper"

RSpec.describe "Hotwire Native path configuration endpoint", type: :request do
  include Warden::Test::Helpers

  def tabs = response.parsed_body.dig("settings", "tabs")

  def sidebar_links(html = response.body)
    Nokogiri::HTML(html).css(".ct-sidebar__menu-wrapper a[href^='/']:has(.menu-name)").map { |a| [a.at_css(".menu-name").text, a["href"]] }
  end

  def menu_links(html = response.body)
    Nokogiri::HTML(html).css(".ct-native-menu a").map { |a| [a.at_css(".ct-native-menu__title").text, a["href"]] }
  end

  def limited_user(*model_names)
    FactoryBot.create(:user).tap do |user|
      model_names.each { |ar_model_name| FactoryBot.create(:ct_permission, ct_role: user.ct_role, ar_model_name:) }
    end
  end

  context "when signed out" do
    it "answers without tabs or any model path" do
      get "/catalyst/hotwire_native/ios"

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      expect(tabs).to eq([])
      expect(response.body).not_to include("demo_forms", "users")
    end
  end

  context "when signed in" do
    it "gives the first four sidebar entries a tab and the rest a More tab" do
      login_as(FactoryBot.create(:admin_user))

      get "/catalyst/hotwire_native/menu"
      first_four = sidebar_links.first(4)
      get "/catalyst/hotwire_native/ios"

      expect(first_four.size).to eq(4)
      expect(tabs.map { |tab| tab.values_at("title", "path") }).to eq(first_four + [["More", "/catalyst/hotwire_native/menu"]])
      expect(response.headers["Cache-Control"]).to eq("no-store")
    end

    it "only gives tabs to what the user may open" do
      login_as(limited_user("User", "BlogPost"))

      get "/catalyst/hotwire_native/android"

      expect(tabs.pluck("path")).to contain_exactly("/catalyst/users", "/catalyst/blog_posts", "/catalyst/hotwire_native/menu")
      expect(response.parsed_body["rules"].first.dig("properties", "uri")).to eq("hotwire://fragment/web")
    end

    it "follows a custom sidebar, taking a group's entries in its place" do
      allow(Catalyst.config).to receive(:sidebar).and_return([
        {display_name: "Content", icon_name: "fa fa-folder", children: [{path: "ct_index_blog_post_path"}, {path: "ct_index_job_path"}]},
        {display_name: "Team", icon_name: "fa fa-users", path: "ct_index_user_path"},
        {display_name: "Help", path: "https://help.example.com"}
      ])
      login_as(limited_user("User", "BlogPost"))

      get "/catalyst/hotwire_native/ios"

      expect(tabs).to eq([
        {"title" => "Blog Posts", "path" => "/catalyst/blog_posts", "icon" => "newspaper", "image" => "fa_solid_newspaper"},
        {"title" => "Team", "path" => "/catalyst/users", "icon" => "person.2", "image" => "fa_solid_users"},
        {"title" => "More", "path" => "/catalyst/hotwire_native/menu", "icon" => "ellipsis"}
      ])
    end
  end

  describe "the More page" do
    it "lists what the sidebar lists" do
      login_as(FactoryBot.create(:admin_user))

      get "/catalyst/hotwire_native/menu"

      expect(menu_links).to eq(sidebar_links)
      expect(menu_links.size).to be > 4
    end

    it "leaves out what the user may not open" do
      login_as(limited_user("User"))

      get "/catalyst/hotwire_native/menu"

      expect(menu_links).to eq([["Users", "/catalyst/users"]])
    end

    it "sends a signed-out visitor to sign in" do
      get "/catalyst/hotwire_native/menu"

      expect(response).to redirect_to("/users/sign_in")
    end
  end

  it "has no route for other platforms" do
    get "/catalyst/hotwire_native/windows"

    expect(response).to have_http_status(:not_found)
  end
end

require "rails_helper"

RSpec.describe "Show page tab nav groups", type: :request do
  let(:user) { catalyst_sign_in }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Grouped Form", user:) }

  def tabs = Nokogiri::HTML5(response.body).at_css("ul.tabs")

  def group_item(name) = tabs.css("li.nav-item").find { |item| item.at_css("> button.nav-link")&.text&.include?(name) }

  def menu_labels(item) = item.css(".menu a.menu-item > span:first-child").map { |label| label.text.squish }

  it "stores group_name on tabs declared with the option" do
    grouped = Catalyst::Model.find_by(name: "DemoForm").available_tabs.select { |tab| tab.group_name == "Related Records" }

    expect(grouped.map(&:action_name)).to contain_exactly("constant_maps", "constants")
  end

  it "renders grouped tabs under a dropdown toggle instead of flat items" do
    get "/catalyst/demo_forms/#{demo_form.id}"

    item = group_item("Related Records")
    expect(item.at_css("> button.nav-link[data-bs-toggle='menu']")["aria-haspopup"]).to eq("menu")
    expect(item.at_css(".menu .menu-header")&.text).to include("Related Records")
    expect(menu_labels(item)).to eq(["Constant Maps", "Constants"])
    expect(tabs.css("li.nav-item > a.nav-link").map(&:text)).not_to include(match(/Constant/))
  end

  it "keeps ungrouped tabs flat and marks the current one" do
    get "/catalyst/demo_forms/#{demo_form.id}"

    expect(tabs.at_css("a.nav-link.active[aria-current='page']").text).to include("Profile")
  end

  it "marks the group and the open tab when a grouped tab is current" do
    get "/catalyst/demo_forms/#{demo_form.id}/constants"

    item = group_item("Related Records")
    expect(item["class"]).to include("nav-overflow-keep")
    expect(item.at_css("> button.nav-link.active")).to be_present
    expect(item.at_css("a.menu-item.active[aria-current='page']").text).to include("Constants")
  end

  it "drops the group when display_if hides all its tabs" do
    demo_form.update!(is_active: false)
    get "/catalyst/demo_forms/#{demo_form.id}"

    expect(group_item("Related Records")).to be_nil
    expect(tabs.css(".menu a.menu-item").map(&:text)).not_to include(match(/Constant/))
  end
end

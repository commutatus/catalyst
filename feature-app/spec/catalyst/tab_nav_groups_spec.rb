require "rails_helper"

RSpec.describe "Show page tab nav groups", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Grouped Form", user:) }

  before { login_as(user) }

  it "stores group_name on tabs declared with the option" do
    grouped = Catalyst::Model.find_by(name: "DemoForm").available_tabs.select { |tab| tab.group_name == "Related Records" }

    expect(grouped.map(&:action_name)).to contain_exactly("constant_maps", "constants")
  end

  it "renders grouped tabs under a dropdown toggle instead of flat items" do
    visit "/catalyst/demo_forms/#{demo_form.id}"

    group_item = find("ul.tabs > li.nav-item", text: "Related Records")
    toggle = group_item.find("button.nav-link[data-bs-toggle='menu']")
    expect(toggle["aria-haspopup"]).to eq("menu")

    expect(page).to have_css("ul.tabs > li.nav-item > a.nav-link", text: "Profile")
    expect(page).to have_no_css("ul.tabs > li.nav-item > a.nav-link", text: "Constants")
    expect(page).to have_no_css("ul.tabs > li.nav-item > a.nav-link", text: "Constant Maps")

    toggle.click
    expect(page).to have_css(".menu a.menu-item", text: "Constants")
    expect(page).to have_css(".menu a.menu-item", text: "Constant Maps")
  end

  it "keeps ungrouped tabs flat and marks the current one" do
    visit "/catalyst/demo_forms/#{demo_form.id}"

    expect(page).to have_css("ul.tabs > li.nav-item > a.nav-link.active[aria-current='page']", text: "Profile")
  end

  it "highlights the group and the current child when a grouped tab is active" do
    visit "/catalyst/demo_forms/#{demo_form.id}/constants"

    expect(page).to have_css("ul.tabs > li.nav-item.nav-overflow-keep button.nav-link.active", text: "Related Records")
    expect(page).to have_css("ul.tabs .menu a.menu-item.active[aria-current='page']", text: "Constants", visible: :all)
  end

  it "hides the group when every tab in it fails display_if" do
    demo_form.update!(is_active: false)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    expect(page).to have_no_css("button.nav-link[data-bs-toggle='menu']", text: "Related Records")
    expect(page).to have_no_css("ul.tabs .menu a.menu-item", text: "Constants", visible: :all)
  end

  it "relocates an overflowing group into the More menu as a stacked submenu" do
    visit "/catalyst/demo_forms/#{demo_form.id}"

    page.execute_script("document.querySelector('.nav-overflow').style.maxWidth = '150px'")
    expect(page).to have_css(".nav-overflow-initialized")
    expect(page).to have_css("ul.tabs > li.nav-item.d-none", visible: :all)

    # Late NavOverflow recalcs (fonts/icon observer) rebuild and close the open More menu, so retry until it settles.
    eventually do
      find(".nav-overflow-toggle").click if page.has_no_css?(".nav-overflow-menu.show", wait: 0)
      expect(page).to have_css(".nav-overflow-menu[data-bs-menu-stacked]", wait: 0)
    end
    expect(page).to have_css(".nav-overflow-menu .submenu > .menu-item", text: "Related Records")

    find(".nav-overflow-menu .submenu > .menu-item", text: "Related Records").click
    expect(page).to have_css(".nav-overflow-menu .menu-back")
    expect(page).to have_css(".nav-overflow-menu .submenu.show > .menu > .menu-header", text: "Related Records")
    expect(page).to have_css(".nav-overflow-menu .submenu .menu a.menu-item", text: "Constants")
    expect(page).to have_css(".nav-overflow-menu .submenu .menu a.menu-item", text: "Constant Maps")

    overflow_y = page.evaluate_script("getComputedStyle(document.querySelector('.nav-overflow-menu .submenu.show > .menu')).overflowY")
    expect(overflow_y).to eq("visible")
  end
end

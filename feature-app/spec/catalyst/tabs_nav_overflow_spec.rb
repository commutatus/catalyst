require "rails_helper"

RSpec.describe "Show page tabs nav-overflow", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let!(:demo_form) { FactoryBot.create(:demo_form, name: "Overflow Form", user:) }

  before { login_as(user) }

  def shrink_tabs_wrapper(width)
    page.execute_script("document.querySelector('.nav-overflow').style.maxWidth = '#{width}px'")
    expect(page).to have_css(".nav-overflow-initialized")
    expect(page).to have_css("ul.tabs > li.nav-item.d-none", visible: :all)
  end

  it "collapses overflowing tabs into a More menu instead of clipping them" do
    visit "/catalyst/demo_forms/#{demo_form.id}"

    expect(page).to have_css(".nav-overflow")
    expect(page).to have_css("ul.tabs.nav")

    expect(page).to have_no_css("ul.tabs > li.nav-item:not(.nav-overflow-item).d-none", visible: :all)
    expect(page).not_to have_css(".nav-overflow-toggle")

    shrink_tabs_wrapper(200)

    expect(page).to have_css("ul.tabs .nav-link.active")
    expect(page).to have_css("ul.tabs > li.nav-item.nav-overflow-keep")
    expect(page).to have_css(".nav-overflow-toggle")

    find(".nav-overflow-toggle").click
    expect(page).to have_css(".nav-overflow-menu a.menu-item")

    toggle_right = page.evaluate_script("document.querySelector('.nav-overflow-toggle').getBoundingClientRect().right")
    expect(toggle_right).to be <= page.evaluate_script("window.innerWidth")

    menu_bottom = page.evaluate_script("document.querySelector('.nav-overflow-menu').getBoundingClientRect().bottom")
    expect(menu_bottom).to be <= page.evaluate_script("window.innerHeight")

    page.execute_script("document.querySelector('.nav-overflow').style.maxWidth = ''")
    expect(page).to have_no_css("ul.tabs > li.nav-item:not(.nav-overflow-item).d-none", visible: :all)
    expect(page).not_to have_css(".nav-overflow-toggle")
  end

  it "recalculates when a nav link's contents grow after init (e.g. late-loaded icons)" do
    page.driver.browser.manage.window.resize_to(1019, 800)
    visit "/catalyst/demo_forms/#{demo_form.id}"

    expect(page).to have_css(".nav-overflow-initialized")
    hidden_before = all("ul.tabs > li.nav-item.d-none", visible: :all).size

    page.execute_script(<<~JS)
      const link = document.querySelector(".nav-item:not(.d-none):not(.nav-overflow-item) .nav-link");
      const icon = document.createElement("i");
      icon.style.display = "inline-block";
      icon.style.width = "300px";
      link.append(icon);
    JS

    expect(page).to have_css("ul.tabs > li.nav-item.d-none", minimum: hidden_before + 1, visible: :all)
    nav_fits = page.evaluate_script(<<~JS)
      document.querySelector(".nav").scrollWidth <= document.querySelector(".nav").clientWidth
    JS
    expect(nav_fits).to eq(true)
  end

  it "re-initializes after Turbo navigation" do
    visit "/catalyst/demo_forms/#{demo_form.id}"
    shrink_tabs_wrapper(200)

    find(".nav-overflow-toggle").click
    menu_item = find(".nav-overflow-menu a.menu-item", text: "History")
    destination = URI.parse(menu_item["href"]).request_uri
    menu_item.click

    expect(page).to have_current_path(destination)
    expect(page).to have_css(".nav-overflow-initialized")

    shrink_tabs_wrapper(200)

    expect(page).to have_css(".nav-overflow-toggle")
    expect(page).to have_css("ul.tabs .nav-link.active")
  end
end

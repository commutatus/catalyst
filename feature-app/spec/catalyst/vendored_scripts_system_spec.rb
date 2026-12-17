require "rails_helper"

RSpec.describe "Vendored scripts", type: :system do
  include Warden::Test::Helpers

  let(:imports) do
    page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      const names = Object.keys(JSON.parse(document.querySelector("script[type=importmap]").text).imports)
        .filter((name) => !name.startsWith("catalyst/") && name !== "application");
      Promise.allSettled(names.map((name) => import(name))).then((results) =>
        done(Object.fromEntries(names.map((name, i) => [name, results[i].reason ? String(results[i].reason) : "ok"]))));
    JS
  end

  before do
    login_as(Catalyst::Testing.create_user(ct_role: Catalyst::Testing.full_access_role))
    visit "#{Catalyst::Engine.mount_path}/demo_forms"
  end

  it "load in the browser" do
    expect(imports).to include("@hotwired/turbo", "turndown", "@rails/activestorage")
    expect(imports.reject { |_name, result| result == "ok" }).to be_empty
  end

  it "make the visible columns list sortable" do
    expect(page).to have_css(".visible-columns-list", visible: :all)
    expect(page.evaluate_script("Boolean(Sortable.get(document.querySelector('.visible-columns-list')))")).to be(true)
  end
end

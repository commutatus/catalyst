require "rails_helper"

RSpec.describe "Icon and flag files", type: :system do
  include Catalyst::Testing::Helpers

  before do
    catalyst_sign_in
    visit "/catalyst/demo_forms/#{FactoryBot.create(:demo_form).id}/edit"
    navigate_to_progressive_field("phone")
    expect(page).to have_css(".iti__flag", visible: :all)
  end

  it "loads every icon font" do
    failed = page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      const fonts = [...document.fonts].filter((font) => font.family.includes("Font Awesome"));
      Promise.allSettled(fonts.map((font) => font.load())).then((results) =>
        done(fonts.length ? results.filter((result) => result.reason).map((result) => String(result.reason)) : ["no icon fonts"]));
    JS

    expect(failed).to be_empty
  end

  it "loads the country flags" do
    loaded = page.evaluate_async_script(<<~JS)
      const done = arguments[arguments.length - 1];
      const image = new Image();
      image.onload = () => done(true);
      image.onerror = () => done(false);
      image.src = getComputedStyle(document.querySelector(".iti__flag")).backgroundImage.slice(5, -2);
    JS

    expect(loaded).to be(true)
  end
end

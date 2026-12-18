require "rails_helper"

RSpec.describe "Font Awesome icons", type: :system do
  include Warden::Test::Helpers

  def glyph(classes)
    page.evaluate_script(<<~JS)
      (() => {
        const icon = document.createElement("i");
        icon.className = #{classes.to_json};
        document.body.append(icon);
        const before = getComputedStyle(icon, "::before");
        return { content: before.content, font: before.fontFamily };
      })()
    JS
  end

  it "draws Pro-style and Pro-only icons with Free's fonts" do
    login_as(FactoryBot.create(:admin_user))
    visit "/catalyst/demo_forms"
    expect(page).to have_css(".catalyst")

    ["fa-light fa-messages", "fal fa-user", "fa-thin fa-user", "fa-duotone fa-user", "fa-sharp fa-user"].each do |classes|
      expect(glyph(classes)).to include("content" => a_string_matching(/\A".+"\z/), "font" => a_string_including("Font Awesome 6 Free")), classes
    end
  end
end

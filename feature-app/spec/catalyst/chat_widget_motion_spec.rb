require "rails_helper"

RSpec.describe "Chat widget motion", type: :system do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }

  before do
    user.ct_role.update!(is_catalyst_ai_enabled: true)
    login_as(user)
    visit "/catalyst/demo_forms"
    wait_for_stimulus_controller(".chat-widget", "chat-widget")
  end

  # Clicks the toggle and reads the widget's state in the same task, before
  # any animation can finish.
  def click_toggle_and_inspect
    page.evaluate_script(<<~JS)
      (() => {
        document.querySelector(".chat-widget__toggle").click();
        const widget = document.querySelector(".chat-widget");
        const panel = widget.querySelector(".chat-widget__panel");
        return {
          classes: [...widget.classList],
          animations: panel.getAnimations().length,
          display: getComputedStyle(panel).display
        };
      })()
    JS
  end

  def panel_inline_style
    page.evaluate_script("document.querySelector('.chat-widget__panel').getAttribute('style')")
  end

  def toggle_icon_opacities
    page.evaluate_script(<<~JS)
      ["open", "close"].map((name) =>
        getComputedStyle(document.querySelector(`.chat-widget__toggle .chat-widget__icon--${name}`)).opacity
      )
    JS
  end

  it "spins the toggle between the sparkle and the cross" do
    expect(toggle_icon_opacities).to eq(%w[1 0])

    find(".chat-widget__toggle").click
    expect(page).to have_css(".chat-widget--open")
    Timeout.timeout(Capybara.default_max_wait_time) { sleep 0.05 until toggle_icon_opacities == %w[0 1] }

    find(".chat-widget__toggle").click
    Timeout.timeout(Capybara.default_max_wait_time) { sleep 0.05 until toggle_icon_opacities == %w[1 0] }
  end

  it "animates the panel in and out" do
    opening = click_toggle_and_inspect
    expect(opening["classes"]).to include("chat-widget--open")
    expect(opening["animations"]).to be_positive

    expect(page).to have_css(".chat-widget__panel", visible: true)
    expect(page).to have_css(".chat-widget--open")
    # Motion's inline end styles are cleared once the animation finishes.
    wait_until_blank { panel_inline_style }

    closing = click_toggle_and_inspect
    expect(closing["classes"]).to include("chat-widget--closing")
    expect(closing["classes"]).not_to include("chat-widget--open")
    expect(closing["animations"]).to be_positive
    expect(closing["display"]).to eq("flex")

    expect(page).to have_no_css(".chat-widget--closing")
    expect(page).to have_css(".chat-widget__panel", visible: :hidden)
    expect(panel_inline_style).to be_blank
  end

  it "reopens smoothly when toggled mid-close" do
    find(".chat-widget__toggle").click
    expect(page).to have_css(".chat-widget--open")
    wait_until_blank { panel_inline_style }

    page.execute_script(<<~JS)
      const toggle = document.querySelector(".chat-widget__toggle");
      toggle.click();
      toggle.click();
    JS

    expect(page).to have_css(".chat-widget--open")
    expect(page).to have_no_css(".chat-widget--closing")
    expect(page).to have_css(".chat-widget__panel", visible: true)
    wait_until_blank { panel_inline_style }
  end

  context "when the user prefers reduced motion" do
    before do
      page.driver.browser.execute_cdp(
        "Emulation.setEmulatedMedia",
        features: [{name: "prefers-reduced-motion", value: "reduce"}]
      )
    end

    # The emulation outlives the example in the shared browser session.
    after { page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: []) }

    it "opens and closes without animating" do
      opening = click_toggle_and_inspect
      expect(opening["classes"]).to include("chat-widget--open")
      expect(opening["animations"]).to eq(0)
      expect(page).to have_css(".chat-widget__panel", visible: true)

      find(".chat-widget__toggle").click
      expect(page).to have_css(".chat-widget__panel", visible: :hidden)
      expect(page).to have_no_css(".chat-widget--closing")
    end
  end

  def wait_until_blank(timeout: Capybara.default_max_wait_time)
    deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + timeout
    until yield.blank?
      raise "Expected the panel's inline style to be cleared" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      sleep 0.05
    end
  end
end

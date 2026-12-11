require "rails_helper"

# ONBOARDING=<key>[,<key>] walks only those tours; ONBOARDING_SCREENSHOTS=1 saves each step to
# artifacts/onboarding_tours/<key>/ for the Feature onboarding workflow to look at.
RSpec.describe "Onboarding tours", type: :system do
  include Catalyst::Testing::Helpers

  let(:user) { catalyst_sign_in }

  only = ENV["ONBOARDING"].to_s.split(",").map(&:strip).presence

  before do
    # So no announcement popover opens on top of the tour.
    Catalyst::Onboarding.all.each_key do |key|
      Catalyst::OnboardingProgress.create!(owner: user, key:, announced_at: Time.current)
    end
  end

  def highlighted
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector(".driver-active-element")
        if (!el) return "nothing"
        const classes = [...el.classList].filter((name) => !name.startsWith("driver-")).join(".")
        return el.tagName.toLowerCase() + (el.id ? "#" + el.id : "") + (classes ? "." + classes : "")
      })()
    JS
  end

  def highlights?(target)
    page.evaluate_script(<<~JS)
      (() => {
        const highlighted = document.querySelectorAll(".driver-active-element")
        return highlighted.length === 1 && highlighted[0].matches(#{target.to_json})
      })()
    JS
  end

  def save_step(key, number, title)
    return unless ENV["ONBOARDING_SCREENSHOTS"].present?

    path = Rails.root.join("artifacts/onboarding_tours", key, format("%02d-%s.png", number, title.parameterize))
    FileUtils.mkdir_p(path.dirname)
    page.driver.browser.save_screenshot(path.to_s)
  end

  Catalyst::Onboarding.definitions.each_value do |definition|
    next if only&.exclude?(definition.key)

    it "walks the #{definition.key} tour, highlighting each step's target" do
      unless definition.available?
        raise "#{definition.key}: its path doesn't resolve to a page in this app" if only

        skip "#{definition.key}: this app doesn't have its page"
      end

      visit definition.tour_path

      definition.steps.each.with_index(1) do |step, number|
        expect(page).to have_css(".driver-popover-title", text: step[:title])
        # The highlight moves over 400ms after the title changes.
        eventually do
          expect(highlights?(step[:target])).to be(true),
            "Step #{number} (#{step[:title]}) highlights #{highlighted}, not #{step[:target]}"
        end
        save_step(definition.key, number, step[:title])

        find(".driver-popover-next-btn").click
      end

      expect(page).to have_no_css(".driver-popover")
      eventually { expect(Catalyst::OnboardingProgress.find_by(owner: user, key: definition.key).completed_at).to be_present }
    end
  end
end

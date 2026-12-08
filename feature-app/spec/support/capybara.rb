require "capybara/rspec"
require "selenium/webdriver"

Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  # Chrome 158 rejects the "*" origin Capybara 3.40 sends on reset, failing every system spec.
  # Unpin once a Capybara release includes https://github.com/teamcapybara/capybara/pull/2868
  options.browser_version = "157"

  options.add_argument("--headless=new")
  options.add_argument("--no-sandbox")
  options.add_argument("--disable-dev-shm-usage")
  options.add_argument("--disable-gpu")
  options.add_argument("--window-size=1400,1400")
  options.add_argument("--disable-extensions")
  options.add_argument("--no-first-run")
  options.add_argument("--no-default-browser-check")
  options.add_argument("--disable-software-rasterizer")
  options.add_argument("--remote-debugging-port=0")
  options.add_argument("--user-data-dir=/tmp/chrome-user-data-#{SecureRandom.hex(8)}")

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

Capybara.default_driver = :selenium_chrome_headless

# CI runners share a few cores between Chrome, Puma and parallel spec processes,
# so a form submit's redirect can take longer than Capybara's 2s default.
Capybara.default_max_wait_time = 5

# Skip CSS transitions and jQuery animations so specs don't wait on modal and
# dropdown fades (and can't click elements that are still animating).
Capybara.disable_animation = true

# An iPhone-sized Chrome that identifies itself the way Hotwire Native's web view does.
Capybara.register_driver :selenium_chrome_hotwire_native do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.browser_version = "157"
  %w[--headless=new --no-sandbox --disable-dev-shm-usage --disable-gpu --disable-extensions].each { |arg| options.add_argument(arg) }
  options.add_argument("--user-data-dir=/tmp/chrome-user-data-#{SecureRandom.hex(8)}")
  options.add_emulation(
    device_metrics: {width: 390, height: 844, pixelRatio: 2, touch: true},
    user_agent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Hotwire Native iOS; Turbo Native iOS;"
  )

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

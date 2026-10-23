require 'capybara/rspec'
require 'selenium/webdriver'

Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new

  options.add_argument('--headless=new')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-dev-shm-usage')
  options.add_argument('--disable-gpu')
  options.add_argument('--window-size=1400,1400')
  options.add_argument('--disable-extensions')
  options.add_argument('--no-first-run')
  options.add_argument('--no-default-browser-check')
  options.add_argument('--disable-software-rasterizer')
  options.add_argument('--remote-debugging-port=0')
  options.add_argument("--user-data-dir=/tmp/chrome-user-data-#{SecureRandom.hex(8)}")

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

Capybara.default_driver = :selenium_chrome_headless

# Skip CSS transitions and jQuery animations so specs don't wait on modal and
# dropdown fades (and can't click elements that are still animating).
Capybara.disable_animation = true

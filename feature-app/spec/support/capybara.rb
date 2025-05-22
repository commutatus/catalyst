require 'capybara/rspec'
require 'selenium/webdriver'

Capybara.register_driver :selenium_chrome_headless do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_argument('--headless')
  options.add_argument('--no-sandbox')
  options.add_argument('--disable-dev-shm-usage')
  options.add_argument('--disable-gpu')
  options.add_argument('--window-size=1400,1400')
  options.add_argument('--remote-debugging-port=0')
  options.add_argument('--disable-dev-tools')
  options.add_argument('--no-first-run')
  options.add_argument('--no-default-browser-check')
  options.add_argument('--disable-extensions')
  options.add_argument("--user-data-dir=/tmp/chrome-user-data-#{SecureRandom.hex(8)}")
  options.add_argument('--disable-software-rasterizer')

  Capybara::Selenium::Driver.new(app, browser: :chrome, options: options)
end

Capybara.javascript_driver = :selenium_chrome_headless

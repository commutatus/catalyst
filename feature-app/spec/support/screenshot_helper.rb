require 'fileutils'

# Screenshots are slow, so by default only failing examples get one.
# Set SCREENSHOTS=1 to capture every system example (CI does this on main).
module ScreenshotHelper
  def self.branch_name
    @branch_name ||= begin
      name = ENV['GITHUB_REF_NAME'] || ENV['GITHUB_HEAD_REF'] || `git rev-parse --abbrev-ref HEAD`.strip
      name.gsub(/[^\^\w\-.]/, '_')
    end
  end
end

RSpec.configure do |config|
  config.after(:each, type: :system) do |spec|
    next unless ENV['SCREENSHOTS'] == '1' || spec.exception

    base_path = "#{Capybara.save_path}/#{ScreenshotHelper.branch_name}"
    FileUtils.mkdir_p(base_path)

    test_name = spec.metadata[:full_description].gsub(/[^0-9A-Za-z-]/, '_')
    timestamp = Time.now.strftime("%H-%M-%S")

    screenshot_path = "#{base_path}/#{test_name}_#{timestamp}.png"

    # rubocop:disable Lint/Debugger
    page.save_screenshot(screenshot_path)
    # rubocop:enable Lint/Debugger
  end
end

require 'fileutils'

RSpec.configure do |config|
  config.after(:each, type: :system) do |spec|
    branch_name = ENV['GITHUB_REF_NAME'] || ENV['GITHUB_HEAD_REF'] || `git rev-parse --abbrev-ref HEAD`.strip
    branch_name = branch_name.gsub(/[^\^\w\-.]/, '_')

    base_path = "#{Capybara.save_path}/#{branch_name}"
    FileUtils.mkdir_p(base_path)

    test_name = spec.metadata[:full_description].gsub(/[^0-9A-Za-z-]/, '_')
    timestamp = Time.now.strftime("%H-%M-%S")

    screenshot_path = "#{base_path}/#{test_name}_#{timestamp}.png"
    page.save_screenshot(screenshot_path)
  end
end

require 'fileutils'

RSpec.configure do |config|
  config.after(:each, type: :system) do |spec|
    date_folder = Time.now.strftime("%d-%m-%Y")
    branch_name = `git rev-parse --abbrev-ref HEAD`.strip
    base_path = "#{Capybara.save_path}/#{date_folder}/#{branch_name}"
    FileUtils.mkdir_p(base_path) unless Dir.exist?(base_path)

    test_name = spec.metadata[:full_description].gsub(/[^0-9A-Za-z-]/, '_')
    timestamp = Time.now.strftime("%H-%M-%S")

    screenshot_path = "#{base_path}/#{test_name}_#{timestamp}.png"
    page.save_screenshot(screenshot_path)
  end
end

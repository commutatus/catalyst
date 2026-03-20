require 'fileutils'

RSpec.configure do |config|
  config.after(:each) do |spec|
		p '-----------------------------'
		p 'spec', spec.metadata[:full_description]
		p 'base_path', Capybara.save_path
		p 'date_folder', Time.now.strftime("%d-%m-%Y")
		p '-----------------------------'
    date_folder = Time.now.strftime("%d-%m-%Y")
    base_path = "#{Capybara.save_path}/#{date_folder}"
		p 'abc - base', base_path
    FileUtils.mkdir_p(base_path) unless Dir.exist?(base_path)

    test_name = spec.metadata[:full_description].gsub(/[^0-9A-Za-z-]/, '_')
		p 'test name', test_name
    timestamp = Time.now.strftime("%H-%M-%S")

    screenshot_path = "#{base_path}/#{test_name}_#{timestamp}.png"
    page.save_screenshot(screenshot_path)
		p '----------done---------------'
  end
end

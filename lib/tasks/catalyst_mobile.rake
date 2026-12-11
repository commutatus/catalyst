require_relative "../catalyst/css_bundler"

namespace :catalyst do
  namespace :mobile do
    desc "Generate the iOS and Android apps (Hotwire Native shells) from config/catalyst_mobile.yml"
    task sync: :environment do
      generator = Catalyst::MobileSync.generator
      if generator.create_settings
        puts "📝 Created #{Catalyst::MobileSync::SETTINGS_FILE} with defaults. " \
             "Set your app name and ids there, then run `#{Catalyst::MobileSync::SYNC_COMMAND}` again."
      end
      Catalyst::CssBundler.npm_install! unless File.directory?(Catalyst::MobileSync::TabIcons::DIR)
      generator.sync!
      puts "✅ Mobile apps generated in #{generator.settings.output_dir}/. Commit the changes."

      ios_dir = File.join(generator.output_dir, "ios")
      if system("which xcodegen > /dev/null 2>&1")
        system("xcodegen", "generate", "--quiet", chdir: ios_dir) || abort("❌ `xcodegen generate` failed in #{ios_dir}.")
        puts "✅ Xcode project created with XcodeGen."
      else
        puts "ℹ️  To build the iOS app, run `xcodegen generate` in #{generator.settings.output_dir}/ios (`brew install xcodegen`)."
      end
    rescue Catalyst::MobileSync::Error => e
      abort "❌ #{e.message}"
    end

    desc "Verify the generated mobile apps match the installed Catalyst and config/catalyst_mobile.yml (fails when out of date)"
    task check: :environment do
      generator = Catalyst::MobileSync.generator
      if !generator.configured?
        abort "❌ Mobile apps are not set up: #{Catalyst::MobileSync::SETTINGS_FILE} is missing. " \
              "Run `#{Catalyst::MobileSync::SYNC_COMMAND}`."
      elsif generator.synced?
        puts "✅ Mobile apps are up to date."
      else
        abort "❌ Mobile apps are out of date. Run `#{Catalyst::MobileSync::SYNC_COMMAND}` and commit."
      end
    end
  end
end

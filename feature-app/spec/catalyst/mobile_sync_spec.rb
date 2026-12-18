require "rails_helper"
require "tmpdir"
require "zlib"

RSpec.describe Catalyst::MobileSync do
  around do |example|
    Dir.mktmpdir do |dir|
      @dir = dir
      example.run
    end
  end

  let(:app_dir) { File.join(@dir, "app").tap { |path| FileUtils.mkdir_p(File.join(path, "config")) } }
  let(:template_dir) { File.join(@dir, "template").tap { |path| FileUtils.cp_r(described_class::TEMPLATE_DIR, path) } }
  let(:settings) do
    {
      "app_name" => "Acme Ops",
      "ios" => {"bundle_id" => "com.acme.ops", "signing_git_url" => "git@github.com:acme/ios-certificates.git"},
      "android" => {"application_id" => "com.acme.ops.admin"},
      "base_url" => "https://admin.acme.example",
      "mount_path" => "/admin",
      "background_color" => "#0b5fff",
      "version" => "2.3.1",
      "build_number" => 42,
      # An opaque logo is copied as it is, which keeps these examples fast.
      "logo" => "config/logo.png"
    }
  end

  def generator = described_class::Generator.new(app_dir:, template_dir:)

  def write_settings(values = settings) = File.write(File.join(app_dir, "config/catalyst_mobile.yml"), values.to_yaml)

  def generated(path) = File.read(File.join(app_dir, "mobile", path))

  def app_generated(path) = File.read(File.join(app_dir, path))

  def png(width, height, color_type: 2)
    channels = (color_type == 6) ? 4 : 3
    chunk = ->(type, body) { [body.bytesize].pack("N") + type + body + [Zlib.crc32(type + body)].pack("N") }
    pixels = Zlib::Deflate.deflate(("\x00".b + "\x10".b * (width * channels)) * height)
    "\x89PNG\r\n\x1A\n".b + chunk.call("IHDR", [width, height, 8, color_type, 0, 0, 0].pack("NNC5")) + chunk.call("IDAT", pixels) + chunk.call("IEND", "")
  end

  # The top-left pixel of an RGB PNG with a single IDAT chunk: skip the row's filter byte.
  def first_pixel(png_data)
    compressed = png_data[/IDAT(.*)IEND/m, 1][0..-9]
    Zlib::Inflate.inflate(compressed).byteslice(1, 3).bytes
  end

  def write_logo(data = png(1024, 1024)) = File.binwrite(File.join(app_dir, "config/logo.png"), data)

  before do
    write_settings
    write_logo
  end

  describe "sync!" do
    it "writes the settings into each platform's own files" do
      generator.sync!

      expect(generated("ios/Config/Catalyst.xcconfig")).to include(
        "CATALYST_APP_NAME = Acme Ops", "CATALYST_BUNDLE_ID = com.acme.ops", "CATALYST_VERSION = 2.3.1",
        "CATALYST_BUILD_NUMBER = 42", "CATALYST_BASE_URL = https:/$()/admin.acme.example", "CATALYST_MOUNT_PATH = /admin"
      )
      expect(generated("android/gradle.properties")).to include(
        "catalystApplicationId=com.acme.ops.admin", "catalystAppName=Acme Ops", "catalystVersionName=2.3.1",
        "catalystVersionCode=42", "catalystBaseUrl=https://admin.acme.example", "catalystMountPath=/admin"
      )
      expect(generated("android/app/src/main/res/values/colors.xml")).to include("#0B5FFF")
      launch_colour = JSON.parse(generated("ios/Catalyst/Assets.xcassets/LaunchBackground.colorset/Contents.json"))
      expect(launch_colour.dig("colors", 0, "color", "components")).to include("red" => "0x0B", "green" => "0x5F", "blue" => "0xFF")
    end

    it "lets only debug builds of the Android app change server at launch" do
      generator.sync!
      kotlin = "android/app/src/main/kotlin/com/commutatus/catalyst"

      expect(generated("#{kotlin}/LaunchActivity.kt").lines.grep(/getStringExtra/)).to all(include("if (BuildConfig.DEBUG)"))
      expect(generated("#{kotlin}/AppConfig.kt")).to include(
        "savedBaseUrl(context)?.takeIf { BuildConfig.DEBUG } ?: BuildConfig.CATALYST_BASE_URL",
        "if (BuildConfig.DEBUG) prefs(context).edit { putString(KEY_BASE_URL"
      )
      expect(generated("#{kotlin}/CatalystApplication.kt")).to include("AppConfig.discardSavedBaseUrl(this)")
    end

    it "keeps the Android app's data out of backups and device transfers" do
      generator.sync!
      application = Nokogiri::XML(generated("android/app/src/main/AndroidManifest.xml")).at_xpath("//application")
      rules = Nokogiri::XML(generated("android/app/src/main/res/xml/data_extraction_rules.xml"))

      expect(application["android:allowBackup"]).to eq("false")
      expect(application["android:dataExtractionRules"]).to eq("@xml/data_extraction_rules")
      %w[cloud-backup device-transfer].each do |section|
        expect(rules.xpath("//#{section}/exclude/@domain").map(&:value)).to include("root", "file", "database", "sharedpref")
      end
    end

    it "keeps the Android tabs request from following redirects" do
      generator.sync!

      expect(generated("android/app/src/main/kotlin/com/commutatus/catalyst/RemoteTabs.kt")).to include("connection.instanceFollowRedirects = false")
    end

    it "builds iOS release apps that only open their own server" do
      generator.sync!
      app_config = generated("ios/Catalyst/AppConfig.swift")

      expect(app_config[/#if DEBUG(.*?)#endif/m, 1]).to include("UserDefaults.standard")
      expect(app_config.sub(/#if DEBUG.*?#endif/m, "")).not_to include("UserDefaults.standard")
      expect(generated("ios/Catalyst/AppDelegate.swift")).to include("AppOriginRouteDecisionHandler()", "OtherOriginRouteDecisionHandler()", "AppConfig.excludeWebDataFromBackup()")
      expect(generated("ios/Catalyst/FormSubmissionPolicyDecisionHandler.swift")).to include("!OriginPolicy.isAppOrigin(url)")
    end

    it "declares the iOS app's use of UserDefaults in a privacy manifest" do
      generator.sync!
      manifest = Nokogiri::XML(generated("ios/Catalyst/PrivacyInfo.xcprivacy"))

      expect(manifest.xpath("//string").map(&:text)).to include("NSPrivacyAccessedAPICategoryUserDefaults", "CA92.1")
      expect(manifest.at_xpath("//key[.='NSPrivacyTracking']/following-sibling::*[1]").name).to eq("false")
    end

    it "points each platform at its own development server when no base URL is set" do
      write_settings(settings.except("base_url"))
      generator.sync!

      expect(generated("ios/Config/Catalyst.xcconfig")).to include("CATALYST_BASE_URL = http:/$()/localhost:3000")
      expect(generated("android/gradle.properties")).to include("catalystBaseUrl=http://10.0.2.2:3000")
    end

    it "flattens a transparent logo onto the background colour for the iOS icon, and keeps it transparent elsewhere" do
      write_settings(settings.except("logo"))
      generator.sync!

      icon_data = File.binread(File.join(app_dir, "mobile", described_class::Generator::BRANDING[:ios_icon]))
      icon = described_class::Png.new(icon_data)
      expect([icon.width, icon.height, icon.alpha?]).to eq([1024, 1024, false])
      expect(first_pixel(icon_data)).to eq([0x0B, 0x5F, 0xFF])
      android_logo = described_class::Png.new(File.binread(File.join(app_dir, "mobile", described_class::Generator::BRANDING[:android_logo])))
      expect(android_logo).to be_alpha
    end

    it "keeps files the app added and removes generated files a newer template dropped" do
      generator.sync!
      own_file = File.join(app_dir, "mobile/ios/Catalyst/Custom.swift")
      File.write(own_file, "// ours")
      FileUtils.rm(File.join(template_dir, "ios/Catalyst/StatusViewController.swift"))
      generator.sync!

      expect(File).to exist(own_file)
      expect(File).not_to exist(File.join(app_dir, "mobile/ios/Catalyst/StatusViewController.swift"))
    end

    it "uses the app's override in place of the gem's template" do
      override = File.join(app_dir, "mobile/overrides/android/app/build.gradle.kts")
      FileUtils.mkdir_p(File.dirname(override))
      File.write(override, "// our build file")
      generator.sync!

      expect(generated("android/app/build.gradle.kts")).to eq("// our build file")
    end

    it "generates the fastlane deployment files without a GitHub workflow when disabled" do
      write_settings(settings.merge("github_actions" => false))
      generator.sync!

      expect(generated("Gemfile")).to include('gem "fastlane"')
      expect(generated("fastlane/Fastfile")).to include('IOS_BUNDLE_ID = "com.acme.ops"', 'ANDROID_APPLICATION_ID = "com.acme.ops.admin"')
      expect(File).not_to exist(File.join(app_dir, ".github/workflows/catalyst-mobile.yml"))
    end

    it "derives the staging apps from the store apps, adding .staging to both ids" do
      generator.sync!

      expect(generated("fastlane/Fastfile")).to include(
        'STAGING_APP_NAME = "Acme Ops Staging"',
        'STAGING_IOS_BUNDLE_ID = "com.acme.ops.staging"',
        'STAGING_ANDROID_APPLICATION_ID = "com.acme.ops.admin.staging"',
        "STAGING_BASE_URL = nil"
      )
    end

    it "uses the staging settings for the staging apps" do
      write_settings(settings.merge("staging" => {"base_url" => "https://staging.acme.example/", "app_name" => "Acme QA"}))
      generator.sync!

      expect(generated("fastlane/Fastfile")).to include('STAGING_APP_NAME = "Acme QA"', 'STAGING_BASE_URL = "https://staging.acme.example"')
    end

    it "stops staging builds that have no staging server, instead of opening production" do
      generator.sync!

      expect(generated("fastlane/Fastfile")).to include(
        "if staging? && !app_base_url",
        "Set staging.base_url in config/catalyst_mobile.yml (or APP_BASE_URL)"
      )
    end

    it "writes the GitHub deployment workflow at the app root by default" do
      generator.sync!

      workflow = app_generated(".github/workflows/catalyst-mobile.yml")
      expect(workflow).to include(
        "name: Mobile deployment",
        "workflow_dispatch:",
        "workflow_call:",
        'working-directory: "mobile"',
        'bundle exec fastlane ios "$LANE"',
        'bundle exec fastlane android "$LANE"',
        "MOBILE_ENV: ${{ inputs.environment || (github.ref_name == 'staging' && 'staging') || 'production' }}",
        "CHANGELOG: ${{ inputs.changelog || 'Improvements and bug fixes.' }}"
      )
    end

    it "signs iOS builds from the configured signing repository" do
      generator.sync!

      expect(generated("fastlane/Fastfile")).to include(
        'MATCH_GIT_URL = "git@github.com:acme/ios-certificates.git"',
        'MATCH_BRANCH = "fastlane-match-ios-signing"'
      )
      expect(app_generated(".github/workflows/catalyst-mobile.yml")).to include("FASTLANE_IOS_MATCH_DEPLOY_KEY: ${{ secrets.FASTLANE_IOS_MATCH_DEPLOY_KEY }}")
    end

    it "uses the configured signing repository and branch for another Apple team" do
      ios = settings["ios"].merge("signing_git_url" => "git@github.com:acme/certificates.git", "signing_branch" => "acme-team")
      write_settings(settings.merge("ios" => ios))
      generator.sync!

      expect(generated("fastlane/Fastfile")).to include('MATCH_GIT_URL = "git@github.com:acme/certificates.git"', 'MATCH_BRANCH = "acme-team"')
    end

    it "uploads beta builds when the generated apps change on main or staging" do
      write_settings(settings.merge("output_dir" => "./apps/mobile/"))
      generator.sync!

      workflow = YAML.safe_load(app_generated(".github/workflows/catalyst-mobile.yml"))
      expect(workflow.dig(true, "push")).to eq("branches" => %w[main staging], "paths" => ["apps/mobile/**"])
    end

    it "draws an Android vector and an iOS template image for each sidebar icon" do
      described_class::Generator.new(app_dir:, template_dir:, tab_icons: ["fa-solid fa-house", "fa-solid fa-house fa-fw"]).sync!

      vector = generated("android/app/src/main/res/drawable/fa_solid_house.xml")
      expect(vector).to include('android:width="24dp"', 'android:viewportWidth="691.2"', 'android:translateX="57.6"', "Font Awesome Free 6.7.2")
      expect(vector.scan("android:pathData=").size).to eq(1)
      image_set = "ios/Catalyst/Assets.xcassets/TabIcons/fa_solid_house.imageset"
      expect(generated("#{image_set}/fa_solid_house.svg")).to include('width="25"', 'viewBox="0 0 691.2 691.2"', "translate(57.6 89.6)")
      expect(JSON.parse(generated("#{image_set}/Contents.json"))["properties"]).to eq("preserves-vector-representation" => true, "template-rendering-intent" => "template")
    end

    it "draws renamed icons and falls back to a free style, leaving Pro-only icons to the native symbols" do
      tab_icons = ["fa fa-th-large", "fa fa-file-text-o", "fa-regular fa-trash", "fa-light fa-calendar", "fa-regular fa-file-user"]
      described_class::Generator.new(app_dir:, template_dir:, tab_icons:).sync!

      drawables = Dir.children(File.join(app_dir, "mobile/android/app/src/main/res/drawable")).grep(/\Afa_/)
      expect(drawables).to contain_exactly("fa_solid_th_large.xml", "fa_solid_file_text_o.xml", "fa_regular_trash.xml", "fa_light_calendar.xml")
      path_data = ->(svg) { File.read(File.join(described_class::TabIcons::DIR, "svgs", svg))[/ d="([^"]+)"/, 1] }
      expect(generated("android/app/src/main/res/drawable/fa_regular_trash.xml")).to include(path_data.call("solid/trash.svg"))
      expect(generated("android/app/src/main/res/drawable/fa_solid_file_text_o.xml")).to include(path_data.call("regular/file-lines.svg"))
    end

    it "removes the generated GitHub workflow when the setting is turned off" do
      write_settings(settings.merge("github_actions" => true))
      generator.sync!
      write_settings(settings.merge("github_actions" => false))
      generator.sync!

      expect(File).not_to exist(File.join(app_dir, ".github/workflows/catalyst-mobile.yml"))
    end
  end

  describe "synced?" do
    before { generator.sync! }

    it "is true right after a sync" do
      expect(generator).to be_synced
    end

    it "goes stale when a setting changes" do
      write_settings(settings.merge("version" => "2.4.0"))

      expect(generator).not_to be_synced
    end

    it "goes stale when the gem's templates change" do
      File.write(File.join(template_dir, "ios/Catalyst/AppDelegate.swift"), "// a newer Catalyst", mode: "a")

      expect(generator).not_to be_synced
    end

    it "goes stale when the logo changes" do
      write_logo(png(1024, 1024) + "\n")

      expect(generator).not_to be_synced
    end

    it "goes stale when a generated file is edited or deleted by hand" do
      File.write(File.join(app_dir, "mobile/android/gradle.properties"), "catalystAppName=Edited\n", mode: "a")
      expect(generator).not_to be_synced

      generator.sync!
      FileUtils.rm(File.join(app_dir, "mobile/ios/project.yml"))
      expect(generator).not_to be_synced
    end

    it "goes stale when the generated GitHub workflow is edited by hand" do
      write_settings(settings.merge("github_actions" => true))
      generator.sync!
      File.write(File.join(app_dir, ".github/workflows/catalyst-mobile.yml"), "# edited\n", mode: "a")

      expect(generator).not_to be_synced
    end

    it "goes stale when the sidebar's icons change" do
      described_class::Generator.new(app_dir:, template_dir:, tab_icons: ["fa-solid fa-house"]).sync!

      expect(described_class::Generator.new(app_dir:, template_dir:, tab_icons: ["fa-solid fa-house fa-fw"])).to be_synced
      expect(described_class::Generator.new(app_dir:, template_dir:, tab_icons: ["fa-solid fa-gear"])).not_to be_synced
    end

    it "goes stale when the engine is mounted somewhere else and the settings leave the mount path out" do
      write_settings(settings.except("mount_path"))
      described_class::Generator.new(app_dir:, template_dir:, default_mount_path: "/catalyst").sync!

      expect(described_class::Generator.new(app_dir:, template_dir:, default_mount_path: "/catalyst")).to be_synced
      expect(described_class::Generator.new(app_dir:, template_dir:, default_mount_path: "/backoffice")).not_to be_synced
    end
  end

  describe "logo validation" do
    it "rejects a logo that is not 1024x1024, naming its size" do
      write_logo(png(512, 256))

      expect { generator.sync! }.to raise_error(described_class::LogoError, /logo\.png is 512x256\. The logo must be a square 1024x1024 PNG/)
    end

    it "rejects a file that is not a PNG" do
      write_logo("GIF89a")

      expect { generator.sync! }.to raise_error(described_class::LogoError, /logo\.png is not a PNG file/)
    end

    it "rejects a logo path that does not exist" do
      write_settings(settings.merge("logo" => "config/missing.png"))

      expect { generator.sync! }.to raise_error(described_class::LogoError, /missing\.png does not exist/)
    end
  end

  describe "settings validation" do
    it "names the setting and what it must be" do
      write_settings(settings.merge("android" => {"application_id" => "acme"}))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /`android\.application_id` is "acme"\. It must be a reverse-domain id/)
    end

    it "has no default iOS signing repository, so the iOS release lane asks for one" do
      write_settings(settings.merge("ios" => {"bundle_id" => "com.acme.ops"}))
      generator.sync!

      expect(generated("fastlane/Fastfile")).to include('MATCH_GIT_URL = ""', "Set ios.signing_git_url")
    end

    it "rejects a setting it does not know, so a typo is not silently ignored" do
      write_settings(settings.merge("backgroud_color" => "#000000"))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /unknown setting: backgroud_color/)
    end

    it "rejects a staging server URL with a path" do
      write_settings(settings.merge("staging" => {"base_url" => "https://staging.acme.example/admin"}))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /`staging\.base_url` is "https:\/\/staging\.acme\.example\/admin"\. It must be an http\(s\) URL/)
    end

    it "rejects a server URL with credentials or a fragment, so neither is built into the apps" do
      ["https://user:secret@admin.acme.example", "https://admin.acme.example#top"].each do |url|
        write_settings(settings.merge("base_url" => url))

        expect { generator.sync! }.to raise_error(described_class::SettingsError, /base_url` is #{Regexp.escape(url.inspect)}\. It must be an http\(s\) URL/)
      end
    end

    it "rejects a staging setting it does not know" do
      write_settings(settings.merge("staging" => {"bundle_id" => "com.acme.qa"}))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /unknown staging setting: bundle_id/)
    end

    it "rejects a signing branch that is not a git branch name" do
      write_settings(settings.merge("ios" => settings["ios"].merge("signing_branch" => "acme team")))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /`ios\.signing_branch` is "acme team"\. It must be a git branch name/)
    end

    it "rejects a non-boolean github_actions setting" do
      write_settings(settings.merge("github_actions" => "yes"))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /`github_actions` is "yes"\. It must be true or false/)
    end

    it "skips the GitHub workflow by default when the apps are generated outside the app" do
      write_settings(settings.merge("output_dir" => "../mobile"))

      expect(described_class::Settings.load(File.join(app_dir, "config/catalyst_mobile.yml")).github_actions).to be(false)
    end

    it "rejects a GitHub workflow when the apps are generated outside the app" do
      write_settings(settings.merge("github_actions" => true, "output_dir" => "../mobile"))

      expect { generator.sync! }.to raise_error(described_class::SettingsError, /`output_dir` is "\.\.\/mobile"\. It must be a path inside the app's root/)
    end
  end

  describe "create_settings" do
    it "writes a starter settings file that syncs as it is" do
      FileUtils.rm(File.join(app_dir, "config/catalyst_mobile.yml"))
      starter = described_class::Generator.new(app_dir:, template_dir:, default_app_name: "Acme Ops")

      expect(starter.create_settings).to be(true)
      expect(starter.settings.to_h).to include(app_name: "Acme Ops", ios_bundle_id: "com.example.acmeops", android_application_id: "com.example.acmeops")
      expect(starter.create_settings).to be(false)
    end
  end

  describe "the development boot check" do
    before do
      allow(Rails.env).to receive(:development?).and_return(true)
      allow(Rails).to receive(:root).and_return(Pathname.new(app_dir))
    end

    it "says nothing in an app with no mobile settings file" do
      FileUtils.rm(File.join(app_dir, "config/catalyst_mobile.yml"))

      expect { described_class.check_mobile_sync! }.not_to output.to_stdout
    end

    it "names the command when the apps are out of date" do
      expect { described_class.check_mobile_sync! }.to output(/rails catalyst:mobile:sync/).to_stdout
    end
  end

  it "keeps this repository's mobile/ in sync with the templates (run `rails catalyst:mobile:sync` in feature-app/)" do
    expect(described_class.generator).to be_synced
  end

  it "deploys this repository's apps from review apps and by hand, never on push" do
    workflow = YAML.safe_load_file(Rails.root.join("../.github/workflows/catalyst-mobile.yml"))

    expect(workflow[true].keys).to contain_exactly("workflow_call", "workflow_dispatch")
    expect(workflow.dig("env", "MOBILE_ENV")).to eq("production")
    expect(workflow["jobs"].keys).to contain_exactly("ios", "android")
  end
end

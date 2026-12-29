require "rails_helper"
require "tmpdir"
require "generators/catalyst/deploy_buttons_generator"

RSpec.describe Catalyst::Generators::DeployButtonsGenerator do
  let(:tmp_dir) { File.realpath(Dir.mktmpdir) }
  let(:app_dir) { File.join(tmp_dir, "my_shop") }
  let(:databases) { %w[primary cache queue] }

  before do
    configurations = databases.to_h { |name| [name, {adapter: "postgresql"}] }
    allow(ActiveRecord::Base).to receive(:configurations).and_return(ActiveRecord::DatabaseConfigurations.new("production" => configurations))
    write "README.md", "# README\n\nHow to use this app.\n"
    git "init", "--quiet"
  end

  after { FileUtils.remove_entry(tmp_dir) }

  def write(path, content)
    file = File.join(app_dir, path)
    FileUtils.mkdir_p(File.dirname(file))
    File.write(file, content)
  end

  def read(path) = File.read(File.join(app_dir, path))

  def git(*arguments) = system("git", *arguments, chdir: app_dir, exception: true)

  def generate
    output = StringIO.new
    original, $stdout = $stdout, output
    described_class.start([], destination_root: app_dir)
    output.string
  ensure
    $stdout = original
  end

  def web_service = YAML.safe_load(read("render.yaml"))["services"].first

  describe "the README" do
    it "explains how to add the repository when there is none yet" do
      expect(generate).to include("After your first push")

      expect(read("README.md")).to include("(https://render.com/deploy)", "bin/rails generate catalyst:deploy_buttons", "How to use this app.")
      expect(read("README.md")).not_to include("replit.com/badge")
    end

    it "points the buttons at the repository when run again, keeping other changes" do
      generate
      write "README.md", read("README.md").sub("Before real use:", "My own notes:")
      git "remote", "add", "origin", "git@github.com:acme/my.shop.git"

      expect(generate).not_to include("After your first push")
      expect(read("README.md")).to include("https://render.com/deploy?repo=https://github.com/acme/my.shop)", "https://replit.com/github.com/acme/my.shop)", "My own notes:")
      expect(read("README.md")).not_to include("After your first push")
      expect { generate }.not_to change { read("README.md") }
    end

    {
      "https://github.com/acme/shop.git" => "https://github.com/acme/shop",
      "https://github.com/acme/shop" => "https://github.com/acme/shop",
      "https://user:secret@github.com/acme/shop.git" => "https://github.com/acme/shop",
      "ssh://git@github.com:22/acme/shop.git" => "https://github.com/acme/shop",
      "git@gitlab.com:acme/team/shop.git" => "https://gitlab.com/acme/team/shop"
    }.each do |remote, url|
      it "links to #{url} for the remote #{remote}" do
        git "remote", "add", "origin", remote
        generate

        expect(read("README.md")).to include("https://render.com/deploy?repo=#{url})")
        expect(read("README.md")).not_to include("user:secret")
        expect(read("README.md").include?("replit.com/badge")).to eq(url.include?("github.com"))
      end
    end

    it "ignores the remote of a repository that contains the app" do
      FileUtils.remove_entry(File.join(app_dir, ".git"))
      system("git", "init", "--quiet", chdir: tmp_dir, exception: true)
      system("git", "remote", "add", "origin", "https://github.com/acme/monorepo", chdir: tmp_dir, exception: true)
      generate

      expect(read("README.md")).not_to include("monorepo")
    end

    it "creates a README when the app has none" do
      File.delete(File.join(app_dir, "README.md"))
      generate

      expect(read("README.md")).to start_with("# My Shop\n\n## Deploy\n")
    end

    it "leaves a README with its own deploy button alone" do
      write "README.md", "[Deploy](https://render.com/deploy?repo=https://github.com/acme/other)\n"

      expect { generate }.not_to change { read("README.md") }
    end
  end

  describe "the config files" do
    it "gives every database the same URL and generates the secrets" do
      generate

      expect(web_service["name"]).to eq("my-shop")
      expect(web_service["envVars"].map { |variable| variable["key"] }).to eq(%w[DATABASE_URL CACHE_DATABASE_URL QUEUE_DATABASE_URL SECRET_KEY_BASE WEB_CONCURRENCY])
      expect(web_service["envVars"]).to include("key" => "SECRET_KEY_BASE", "generateValue" => true)
      expect(read(".replit")).to include("export CACHE_DATABASE_URL=$DATABASE_URL QUEUE_DATABASE_URL=$DATABASE_URL\n", "replitManagedMigrations = false")
      expect(File.executable?(File.join(app_dir, "bin/deploy-database"))).to be(true)
    end

    it "adds the settings that the app supports" do
      write "config/puma.rb", %(plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]\n)
      write "config/routes.rb", %(get "up" => "rails/health#show"\n)
      write "db/seeds.rb", %(User.create!(email: ENV["FIRST_USER_EMAIL"])\n)
      generate

      expect(web_service["healthCheckPath"]).to eq("/up")
      expect(web_service["envVars"]).to include({"key" => "FIRST_USER_EMAIL", "sync" => false}, {"key" => "FIRST_USER_PASSWORD", "generateValue" => true}, {"key" => "SOLID_QUEUE_IN_PUMA", "value" => "true"}, {"key" => "SOLID_QUEUE_SUPERVISOR_MODE", "value" => "async"})
      expect(read(".replit")).to include("SOLID_QUEUE_IN_PUMA=true")
    end

    it "lets jobs run in Puma's own process once, when Solid Queue supports it" do
      write "config/puma.rb", %(plugin :solid_queue if ENV["SOLID_QUEUE_IN_PUMA"]\n)
      allow(Gem).to receive(:loaded_specs).and_return("solid_queue" => instance_double(Gem::Specification, version: Gem::Version.new("1.2.4")))
      expect { generate }.not_to change { read("config/puma.rb") }

      allow(Gem).to receive(:loaded_specs).and_return("solid_queue" => instance_double(Gem::Specification, version: Gem::Version.new("1.10.0")))
      2.times { generate }
      expect(read("config/puma.rb").scan("solid_queue_mode ENV").size).to eq(1)
    end

    it "keeps files that already exist" do
      files = %w[render.yaml .replit bin/deploy-database]
      files.each { |file| write file, "mine\n" }
      generate

      expect(files.map { |file| read(file) }).to all(eq("mine\n"))
    end
  end
end

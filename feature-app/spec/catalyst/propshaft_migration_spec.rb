require "rails_helper"
require "catalyst/upgrade/propshaft_migration"
require "rake"

RSpec.describe "catalyst:propshaft codemod" do
  let(:runner) { Catalyst::Upgrade::PropshaftMigration::Runner.new(root: @root) }

  around do |example|
    Dir.mktmpdir do |dir|
      @root = Pathname(dir)
      example.run
    end
  end

  def write(path, content = "")
    @root.join(path).dirname.mkpath
    @root.join(path).write(content)
  end

  def read(path) = @root.join(path).read

  def migrate(path, content)
    write(path, content)
    runner.apply!
    read(path)
  end

  def flags = runner.flags.map { |flag| [[flag.path, flag.line].compact.join(":"), flag.message].join(" ") }

  describe "Ruby" do
    before { write "app/assets/images/logo.png" }

    it "removes the Sprockets gems, with options, conditions and continuation lines" do
      source = <<~RUBY
        gem "rails"
        # The original asset pipeline for Rails [https://github.com/rails/sprockets-rails]
        gem "sprockets-rails", require: false
        gem "sassc-rails",
          "~> 2.1"
        gem "sass-rails" if ENV["SASS"]
        gem "sassc"
        # Keep me
        gem "puma"
      RUBY

      expect(migrate("Gemfile", source)).to eq(%(gem "rails"\ngem "sassc"\n# Keep me\ngem "puma"\n))
      expect(flags).to contain_exactly(a_string_starting_with("Gemfile:2 installs sassc"))
    end

    it "removes requires and settings that Propshaft ignores, and keeps the others" do
      source = <<~RUBY
        require "sprockets/railtie"
        require "rails/all"

        Rails.application.configure do
          # Compress CSS using a preprocessor.
          # config.assets.css_compressor = :sass
          config.assets.css_compressor = nil

          config.assets.quiet = true
          config.assets.precompile += %w[
            admin.js
          ]
          config.assets.precompile << "x.js"
          config.assets.version = "2"

          # Do not fall back to assets pipeline if a precompiled asset is missed.
          config.assets.compile = false
        end
      RUBY

      expect(migrate("config/environments/production.rb", source)).to eq(<<~RUBY)
        require "rails/all"

        Rails.application.configure do
          config.assets.quiet = true
          config.assets.version = "2"
        end
      RUBY
    end

    it "flags Sprockets APIs, and a removal that shares its line with other code" do
      write "config/initializers/assets.rb", <<~RUBY
        Rails.application.config.assets.configure { |env| env }
        Rails.application.config.assets.manifest = "x"
        Rails.application.config.assets.compile = true; foo
        Rails.application.assets.find_asset("logo.png").to_s
        Sprockets.register_engine ".x", X
      RUBY

      expect(flags).to contain_exactly(
        /assets.rb:1 configures the Sprockets environment/, /assets.rb:2 sets the Sprockets manifest/, /assets.rb:3 has no effect/,
        /assets.rb:4 uses the Sprockets API/, /assets.rb:5 still uses Sprockets/, /assets.rb:5 extends Sprockets/
      )
    end

    it "rewrites hardcoded URLs where a helper can be called" do
      expect(migrate("app/helpers/logo_helper.rb", <<~RUBY)).to eq(<<~RUBY2)
        module LogoHelper
          def logo = image_tag(url.presence || "/assets/logo.png", data: {src: "/assets/logo.png"})
          def self.path = '/assets/logo.png'
        end
      RUBY
        module LogoHelper
          def logo = image_tag(url.presence || "logo.png", data: {src: asset_path("logo.png")})
          def self.path = ActionController::Base.helpers.asset_path('logo.png')
        end
      RUBY2
    end

    it "flags hardcoded URLs that run at boot or in specs" do
      write "config/application.rb", %(config.x.project_settings.logo_url = "/assets/logo.png"\n)
      write "app/models/user.rb", %(class User\n  LOGO = "/assets/logo.png"\n  def a = "/assets/\#{b}.png"\nend\n)
      write "spec/user_spec.rb", %(expect(page).to have_css("img[src='/assets/logo.png']")\n)

      expect(runner.changes).to be_empty
      expect(flags).to contain_exactly(
        %r{config/application.rb:1 .*move the file to public/}, /user.rb:2 .*digest/, /user.rb:3 builds/, /user_spec.rb:1 .*compare/
      )
    end

    it "leaves routes, file paths and other servers' URLs alone" do
      write "app/models/asset.rb", <<~'RUBY'
        def link = "#{host}/cm_admin/assets/#{id}"
        def file = Rails.root.join("app/assets/images/logo.png")
        def cdn = "https://cdn.example.com/assets/logo.png"
      RUBY

      expect(runner.changes).to be_empty
      expect(flags).to be_empty
    end

    it "flags missing assets, which raise with Propshaft" do
      write "app/helpers/a_helper.rb", <<~RUBY
        image_tag("logo.png")
        image_tag("gone.png")
        image_tag("/public.png")
        stylesheet_link_tag "site", "data-turbo-track": "reload"
        stylesheet_link_tag :app
      RUBY
      write "app/assets/stylesheets/site.scss"

      expect(flags).to contain_exactly(
        /:2 uses gone.png/, /:4 links site.css, but nothing compiles .*add "site.scss" to config.layout_css_files/, /:5 links every stylesheet/
      )
    end

    it "accepts stylesheets that the Catalyst build compiles" do
      write "app/assets/stylesheets/application.scss"
      write "app/assets/stylesheets/site.scss"
      write "config/initializers/catalyst.rb", %(config.layout_css_files = ["site.scss"]\n)
      write "app/views/layouts/a.html.erb", %(<%= stylesheet_link_tag "application", "site", "catalyst/application", media: "all" %>\n)

      expect(flags).to be_empty
    end
  end

  describe "templates" do
    before { write "app/assets/images/logo.png" }

    it "rewrites ERB markup and code" do
      digest = "a" * 64
      source = <<~ERB
        <img src="/assets/logo.png" srcset="/assets/logo.png 1x, /assets/logo.png 2x">
        <div style="background: url('/assets/logo-#{digest}.png')">
        <%= image_tag "/assets/logo.png", data: {src: "/assets/logo.png"} %>
      ERB

      expect(migrate("app/views/a.html.erb", source)).to eq(<<~ERB)
        <img src="<%= asset_path("logo.png") %>" srcset="<%= asset_path("logo.png") %> 1x, <%= asset_path("logo.png") %> 2x">
        <div style="background: url('<%= asset_path("logo.png") %>')">
        <%= image_tag "logo.png", data: {src: asset_path("logo.png")} %>
      ERB
      expect(flags).to be_empty
    end

    it "rewrites Slim attributes, code, text and embedded scripts into Slim that renders the digested URL" do
      source = <<~SLIM
        img src="/assets/logo.png" alt="Logo"
        div style="background: url('/assets/logo.png')"
        = image_tag "/assets/logo.png"
        p= nil || '/assets/logo.png'
        / img src="/assets/logo.png"
        javascript:
          var logo = "/assets/logo.png";
        | <img src="/assets/logo.png">
      SLIM
      result = migrate("app/views/a.html.slim", source)

      expect(result).to eq(<<~'SLIM')
        img src=asset_path("logo.png") alt="Logo"
        div style="background: url('#{asset_path("logo.png")}')"
        = image_tag "logo.png"
        p= nil || asset_path('logo.png')
        / img src="/assets/logo.png"
        javascript:
          var logo = "#{asset_path("logo.png")}";
        | <img src="#{asset_path("logo.png")}">
      SLIM
      view = Class.new do
        def asset_path(name) = "/assets/#{name.sub(".", "-abc123.")}"

        def image_tag(name) = %(<img src="#{asset_path(name)}">)
      end.new
      html = Slim::Template.new(disable_escape: true) { result }.render(view)
      expect(html.scan("/assets/logo-abc123.png").size).to eq(6)
      expect(html).not_to include("/assets/logo.png")
    end

    it "leaves a URL inside a longer Ruby string for a person" do
      write "app/views/a.html.erb", %(<%= tag.div style: "background: url('/assets/logo.png')" %>\n)

      expect(runner.changes).to be_empty
      expect(flags).to contain_exactly(/erb:1 .*use asset_path/)
    end

    it "rewrites Haml code and flags HTML-style attributes" do
      result = migrate("app/views/a.html.haml", %(%img{src: "/assets/logo.png"}\n= image_tag "/assets/logo.png"\n%img(src="/assets/logo.png")\n))

      expect(result).to eq(%(%img{src: asset_path("logo.png")}\n= image_tag "logo.png"\n%img(src="/assets/logo.png")\n))
      expect(flags).to contain_exactly(/haml:3 .*use asset_path/)
    end

    it "flags URLs it can't resolve, static pages and bare Catalyst image constants" do
      write "app/views/a.html.slim", %(img src="/assets/gone.png"\nimg src="/assets/\#{name}.png"\nimg src=Catalyst::PREVIEW_NOT_AVAILABLE_IMAGE_PATH\n)
      write "public/404.html", %(<img src="/assets/logo.png">\n)

      expect(flags).to contain_exactly(
        /slim:1 .*isn't in the asset folders/, /slim:2 builds/, /slim:3 .*wrap it in image_path/, %r{404.html:1 .*move the file to public/}
      )
    end
  end

  describe "stylesheets" do
    before { write "app/assets/images/bg.png" }

    it "rewrites the Sass helpers and hardcoded URLs" do
      source = <<~'SCSS'
        a { background: image-url("bg.png") no-repeat; }
        b { background: asset_url('bg.png'); }
        c { background: url(image-path("bg.png")); }
        d { src: font-url("a.eot?#iefix"); }
        e { background: url(/assets/bg.png); }
        f { background: image-url("#{$name}.png"); }
        g { background: url("bg.png"); }
        h { background: image-url("https://example.com/a.png"); }
        i { background: image-url($bg); }
        j { background: url("intl-tel-input/build/img/flags.webp"); }
      SCSS

      expect(migrate("app/assets/stylesheets/application.scss", source)).to eq(<<~'SCSS')
        a { background: url("/bg.png") no-repeat; }
        b { background: url("/bg.png"); }
        c { background: url("/bg.png"); }
        d { src: url("/a.eot?#iefix"); }
        e { background: url("/bg.png"); }
        f { background: url("/#{$name}.png"); }
        g { background: url("bg.png"); }
        h { background: url("https://example.com/a.png"); }
        i { background: image-url($bg); }
        j { background: url("/catalyst/intl-tel-input/flags.webp"); }
      SCSS
      expect(flags).to contain_exactly(/:4 has url/, /:9 uses a Sprockets Sass helper/)
    end

    it "roots URLs in nested stylesheets so that Propshaft finds the file" do
      migrate("app/assets/stylesheets/admin/site.css", "a { background: url(bg.png) }\nb { background: url(../images/bg.png) }\n")

      config = ActiveSupport::OrderedOptions.new.merge!(
        paths: [@root.join("app/assets/stylesheets"), @root.join("app/assets/images")], version: "1", prefix: "/assets",
        compilers: [["text/css", Propshaft::Compiler::CssAssetUrls]], output_path: @root.join("public/assets")
      )
      css = Propshaft::Assembly.new(config).load_path.find("admin/site.css").compiled_content
      expect(css).to match(%r{a \{ background: url\("/assets/bg-\h+\.png"\)})
      expect(flags).to contain_exactly(%r{site.css:2 .*did you mean url\("/bg.png"\)})
    end

    it "converts directives in plain CSS only when every file is known" do
      write "app/assets/stylesheets/reset.css"
      write "app/assets/stylesheets/b.css", "/*\n *= require reset\n *= require_tree .\n */\n"
      result = migrate("app/assets/stylesheets/a.css", "/*\n *= require reset\n *= require_self\n */\na {}\n")

      expect(result).to eq(%(@import url("/reset.css");\na {}\n))
      expect(read("app/assets/stylesheets/b.css")).to include("require reset", "require_tree .")
      expect(flags).to contain_exactly(/b.css:2 has `require reset`/, /b.css:3 has `require_tree .`/)
    end

    it "converts ERB stylesheets that only look up assets and flags the rest" do
      write "app/assets/stylesheets/a.css.erb", "a { background: url(<%= asset_path 'bg.png' %>) }\n"
      write "app/assets/stylesheets/b.css.erb", "<% 2.times do %>a { background: url(<%= asset_path 'bg.png' %>) }<% end %>\n"
      runner.apply!

      expect(read("app/assets/stylesheets/a.css")).to eq(%(a { background: url("/bg.png") }\n))
      expect(@root.join("app/assets/stylesheets/a.css.erb")).not_to exist
      expect(read("app/assets/stylesheets/b.css.erb")).to include("<%= asset_path 'bg.png' %>")
      expect(flags).to contain_exactly(/b.css.erb needs a preprocessor/)
    end
  end

  describe "scripts" do
    before { write "app/assets/images/logo.png" }

    it "rewrites whole strings to RAILS_ASSET_URL and flags the rest" do
      write "app/views/pwa/service-worker.js", %(cache("/assets/logo.png");\n)
      source = <<~JS
        import { DEFAULT_PREVIEW_IMAGE_SRC } from "catalyst/controllers/upload_preview_helpers";
        img.src = "/assets/logo.png";
        load('/assets/logo.png');
        html = `<img src="/assets/logo.png">`;
        img.src = `/assets/${name}.png`;
        //= require jquery
      JS

      expect(migrate("app/javascript/a.js", source)).to eq(<<~JS)
        import { DEFAULT_PREVIEW_SRC } from "catalyst/controllers/upload_preview_helpers";
        img.src = RAILS_ASSET_URL("/logo.png");
        load(RAILS_ASSET_URL("/logo.png"));
        html = `<img src="/assets/logo.png">`;
        img.src = `/assets/${name}.png`;
        //= require jquery
      JS
      expect(flags).to contain_exactly(
        /a.js:4 .*RAILS_ASSET_URL/, /a.js:5 builds/, /a.js:6 has a Sprockets directive/, /service-worker.js:1 .*RAILS_ASSET_URL/
      )
    end
  end

  describe "project files" do
    it "deletes the manifest, unless it links a folder that Propshaft doesn't serve" do
      write "app/assets/config/manifest.js", "//= link_tree ../images\n//= link_tree ../../javascript .js\n//= link_directory ../stylesheets .css\n"
      write "app/assets/config/admin_manifest.js", "//= link_tree ../../../node_modules/icons\n"
      runner.apply!

      expect(@root.join("app/assets/config/manifest.js")).not_to exist
      expect(@root.join("app/assets/config/admin_manifest.js")).to exist
      expect(flags).to contain_exactly(/admin_manifest.js links .*node_modules\/icons/)
    end

    it "flags gems that bring Sprockets in, and scripts that use it" do
      write "Gemfile.lock", "GEM\n  specs:\n    old_admin (1.0)\n      sprockets-rails (>= 2)\n    sass-rails (6.0)\n      sassc-rails (~> 2.1)\n"
      write "Dockerfile", "RUN cp public/assets/.sprockets-manifest-1.json /tmp\n"

      expect(flags).to contain_exactly(/Gemfile.lock:4 old_admin depends on sprockets-rails/, /Dockerfile:1 reads public/, /Dockerfile:1 names the Sprockets/)
    end

    it "changes nothing on a second run" do
      write "app/assets/images/logo.png"
      write "Gemfile", %(gem "sprockets-rails"\ngem "rails"\n)
      write "app/views/a.html.erb", %(<img src="/assets/logo.png">\n)
      write "app/assets/stylesheets/a.css", %(a { background: url("/assets/logo.png") }\n)
      runner.apply!

      second = Catalyst::Upgrade::PropshaftMigration::Runner.new(root: @root)
      expect(second.changes).to be_empty
      expect(second.deletions).to be_empty
      expect(second.flags).to be_empty
    end

    it "finds nothing to change in the feature app's Ruby and assets" do
      paths = Rails.application.config.assets.paths
      runner = Catalyst::Upgrade::PropshaftMigration::Runner.new(root: Rails.root, asset_paths: paths)

      expect(runner.changes.map(&:from)).to be_empty
      expect(runner.deletions).to be_empty
    end
  end

  describe "rake task" do
    before do
      Rails.application.load_tasks unless Rake::Task.task_defined?("catalyst:propshaft")
      allow(Rails).to receive(:root).and_return(@root)
      write "Gemfile", %(gem "sprockets-rails"\n)
    end

    def run_task(env = {})
      env.each { |key, value| ENV[key] = value }
      Rake::Task["catalyst:propshaft"].reenable
      Rake::Task["catalyst:propshaft"].invoke
    ensure
      env.each_key { |key| ENV.delete(key) }
    end

    it "prints a dry run by default, and applies with the next steps" do
      expect { run_task }.to output(/dry run.*Gemfile \(1 line/m).to_stdout
      expect(read("Gemfile")).to include("sprockets-rails")
      expect { run_task("APPLY" => "1") }.to output(/Done.*bundle install.*assets:clobber/m).to_stdout
      expect(read("Gemfile")).to be_empty
    end

    it "refuses to apply with uncommitted changes" do
      system("git", "-C", @root.to_s, "init", "-q", exception: true)

      expect { run_task("APPLY" => "1") }.to raise_error(SystemExit).and output(/Commit or stash/).to_stderr
      expect(read("Gemfile")).to include("sprockets-rails")
    end
  end
end

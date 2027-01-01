namespace :catalyst do
  run_codemod = lambda do |runner|
    apply = ENV["APPLY"] == "1"
    if apply && ENV["FORCE"] != "1" && !`git -C #{runner.root} status --porcelain 2>/dev/null`.strip.empty?
      abort "Commit or stash your changes first, so the upgrade can be reviewed and undone with git."
    end

    runner.apply! if apply
    runner.report($stdout, diff: ENV["DIFF"] == "1", applied: apply)
  end

  desc "Rewrite this app from Catalyst names to Catalyst names (a dry run unless APPLY=1; DIFF=1 shows the changes)"
  task :upgrade do
    require "catalyst/upgrade"

    root = (defined?(Rails) && Rails.root) || Pathname.pwd
    if ENV["APPLY"] == "1" && ENV["FORCE"] != "1" && !Catalyst::Upgrade.ready?
      abort "The Catalyst engine is not installed yet. Switch the Gemfile to the catalyst gem first, " \
        "or run without APPLY=1 for a dry run."
    end

    run_codemod.call(Catalyst::Upgrade::Runner.new(root:))
  end

  # Doesn't load :environment, as Catalyst refuses to boot while the app still has Sprockets.
  desc "Move this app from Sprockets to Propshaft (a dry run unless APPLY=1; DIFF=1 shows the changes)"
  task :propshaft do
    require "catalyst/upgrade/propshaft_migration"

    engines = Rails::Engine.subclasses.reject { |engine| engine.abstract_railtie? || engine <= Rails::Application }
    asset_paths = engines.flat_map do |engine|
      %w[app/assets lib/assets vendor/assets].flat_map { |folder| engine.instance.paths[folder].existent_directories }
    end
    asset_paths << Catalyst::Engine.root.join("vendor/javascript")
    asset_paths -= [Catalyst::Engine.root.join("app/assets/stylesheets").to_s]
    run_codemod.call(Catalyst::Upgrade::PropshaftMigration::Runner.new(root: Rails.root, asset_paths:))
  end

  desc "Rewrite stored Catalyst class names (CtRole) to Catalyst ones; run after deploying the Catalyst upgrade"
  task backfill_class_names: :environment do
    updated = Catalyst::Upgrade::ClassNameBackfill.run
    if updated.empty?
      puts "✅ No Catalyst class names left to rewrite."
    else
      updated.each { |column, count| puts "  #{column}: #{count} row(s)" }
    end
  end
end

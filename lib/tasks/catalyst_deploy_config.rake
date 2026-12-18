namespace :catalyst do
  namespace :deploy_config do
    desc "Sync Catalyst bundled deploy config folders (e.g. .hatchbox) into the app root"
    task sync: :environment do
      unless Catalyst::ConfigDeploySync.installed?
        abort "❌ Deploy config is not installed. Run `rails g catalyst:hatchbox` to opt in."
      end

      Catalyst::ConfigDeploySync.sync!
      puts "✅ Deploy config synced. Commit the changes before deploying."
    end

    desc "Verify bundled deploy config folders match the installed Catalyst checksum (fails when out of date)"
    task check: :environment do
      if !Catalyst::ConfigDeploySync.installed?
        puts "ℹ️  Deploy config is not installed (run `rails g catalyst:hatchbox` to opt in). Nothing to check."
      elsif Catalyst::ConfigDeploySync.synced?
        puts "✅ Deploy config is up to date."
      else
        abort "❌ Deploy config is out of date. " \
              "Run `rails catalyst:deploy_config:sync` and commit."
      end
    end
  end
end

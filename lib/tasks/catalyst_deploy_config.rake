namespace :catalyst do
  namespace :deploy_config do
    desc "Sync cm-admin bundled deploy config folders (e.g. .hatchbox) into the app root"
    task sync: :environment do
      Catalyst::ConfigDeploySync.sync!
      puts "✅ Deploy config synced. Commit the changes before deploying."
    end

    desc "Verify bundled deploy config folders match the installed cm-admin checksum (fails when out of date)"
    task check: :environment do
      if Catalyst::ConfigDeploySync.synced?
        puts "✅ Deploy config is up to date."
      else
        abort "❌ Deploy config is out of date. " \
              "Run `rails catalyst:deploy_config:sync` and commit."
      end
    end
  end
end

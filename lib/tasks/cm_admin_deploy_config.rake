namespace :cm_admin do
  namespace :deploy_config do
    desc "Sync cm-admin bundled deploy config folders (e.g. .hatchbox) into the app root"
    task sync: :environment do
      CmAdmin::ConfigDeploySync.sync!
      puts "✅ Deploy config synced. Commit the changes before deploying."
    end

    desc "Verify bundled deploy config folders match the installed cm-admin checksum (fails when out of date)"
    task check: :environment do
      if CmAdmin::ConfigDeploySync.synced?
        puts "✅ Deploy config is up to date."
      else
        abort "❌ Deploy config is out of date. " \
              "Run `rails cm_admin:deploy_config:sync` and commit."
      end
    end
  end
end

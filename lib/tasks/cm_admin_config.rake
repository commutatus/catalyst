namespace :cm_admin do
  namespace :config do
    desc 'Sync cm-admin bundled config folders (e.g. .hatchbox) into the app root'
    task sync: :environment do
      CmAdmin::ConfigSync.sync!
      puts "✅ Config synced (v#{CmAdmin::CONFIG_VERSION}). Commit the changes before deploying."
    end

    desc 'Verify bundled config folders match the installed cm-admin version (fails when out of date)'
    task check: :environment do
      if CmAdmin::ConfigSync.synced?
        puts '✅ Config is up to date.'
      else
        abort '❌ Catalyst Config is out of date. ' \
              'Run `rake cm_admin:config:sync` and commit.'
      end
    end
  end
end

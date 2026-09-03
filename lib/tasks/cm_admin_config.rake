namespace :cm_admin do
  namespace :config do
    desc 'Sync cm-admin bundled config folders (e.g. .hatchbox) into the app root'
    task :sync, [:folder] => :environment do |_task, args|
      folders = args[:folder] ? [args[:folder].to_sym] : CmAdmin::ConfigSync::CONFIG_FOLDERS
      folders.each { |folder| CmAdmin::ConfigSync.sync!(folder: folder) }
      puts "✅ Config synced (v#{CmAdmin::CONFIG_VERSION}). Commit the changes before deploying."
    end

    desc 'Verify bundled config folders match the installed cm-admin version (fails when out of date)'
    task :check, [:folder] => :environment do |_task, args|
      outdated = args[:folder] ? (CmAdmin::ConfigSync.outdated & [args[:folder].to_sym]) : CmAdmin::ConfigSync.outdated

      if outdated.empty?
        puts '✅ Config folders are up to date.'
      else
        abort "❌ Config folders out of date: #{outdated.map { |folder| ".#{folder}" }.join(', ')}. " \
              'Run `rake cm_admin:config:sync` and commit.'
      end
    end
  end
end

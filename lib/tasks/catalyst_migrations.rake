namespace :catalyst do
  desc "Copy pending Catalyst migrations into the app's db/migrate"
  task install_migrations: :environment do
    generated =
      begin
        Catalyst::MigrationInstaller.install_pending!
      rescue ActiveRecord::ActiveRecordError => e
        abort "catalyst: could not read the database schema to check pending migrations (#{e.class}: #{e.message})"
      end

    if generated.empty?
      puts "✅ No pending Catalyst migrations."
    else
      puts "\n📦 Generated Catalyst migrations:"
      generated.each do |path|
        puts "  - #{Pathname.new(path).relative_path_from(Rails.root)}"
      end
      puts "\nRun `rails db:migrate` to apply them."
    end
  end
end

namespace :catalyst do
  desc "Rewrite stored cm-admin class names (CmRole) to Catalyst ones; run after deploying the Catalyst upgrade"
  task backfill_class_names: :environment do
    updated = Catalyst::ClassNameBackfill.run
    if updated.empty?
      puts "✅ No cm-admin class names left to rewrite."
    else
      updated.each { |column, count| puts "  #{column}: #{count} row(s)" }
    end
  end
end

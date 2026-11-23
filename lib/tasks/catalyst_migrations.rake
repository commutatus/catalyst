namespace :catalyst do
  desc "Copy pending cm-admin migrations into the app's db/migrate"
  task install_migrations: :environment do
    generated =
      begin
        Catalyst::MigrationInstaller.install_pending!
      rescue ActiveRecord::ActiveRecordError => e
        abort "cm_admin: could not read the database schema to check pending migrations (#{e.class}: #{e.message})"
      end

    if generated.empty?
      puts "✅ No pending cm-admin migrations."
    else
      puts "\n📦 Generated cm-admin migrations:"
      generated.each do |path|
        puts "  - #{Pathname.new(path).relative_path_from(Rails.root)}"
      end
      puts "\nRun `rails db:migrate` to apply them."
    end
  end
end

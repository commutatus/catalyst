namespace :cm_admin do
  desc "Copy pending cm-admin migrations into the app's db/migrate"
  task install_migrations: :environment do
    generated = CmAdmin::MigrationInstaller.install_pending!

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

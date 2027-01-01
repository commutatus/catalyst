namespace :catalyst do
  desc "Load the schema of each database that has none of its tables yet, also when they share one database"
  task load_missing_schemas: :environment do
    loaded = Catalyst::SchemaLoader.load_missing!
    puts loaded.empty? ? "Every schema is already loaded." : "Loaded the schema of: #{loaded.join(", ")}"
  end
end

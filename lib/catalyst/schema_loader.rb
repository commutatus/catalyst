module Catalyst::SchemaLoader
  module_function

  # Loads the schema of each configured database whose tables are all missing. Unlike db:prepare, it
  # also works when several of them (Rails' cache, queue and cable) point at one shared database.
  def load_missing!
    configs = ActiveRecord::Base.configurations.configs_for(env_name: Rails.env)
    configs.select { |config| load_missing(config) }.map(&:name)
  end

  def load_missing(config)
    tasks = ActiveRecord::Tasks::DatabaseTasks
    file = tasks.schema_dump_path(config)
    return false unless file && File.exist?(file)

    tables = File.read(file).scan(/^\s*create_table "([^"]+)"/).flatten
    existing = tasks.with_temporary_connection(config, &:tables)
    return false if tables.empty? || tables.intersect?(existing)

    tasks.load_schema(config)
    true
  end
end

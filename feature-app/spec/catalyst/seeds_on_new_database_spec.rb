require "rails_helper"
require "open3"

RSpec.describe "Seeding a new database" do
  let(:env_number) { "#{ENV["TEST_ENV_NUMBER"]}_seeds" }
  let(:database) { "#{Rails.configuration.x.project_settings.slug}_test#{env_number}" }

  # db/schema.rb names the newest Rails version, which older ones in the appraisal matrix refuse to load.
  let(:schema_file) do
    Tempfile.create(["schema", ".rb"]).tap do |file|
      file.write(Rails.root.join("db/schema.rb").read.sub(/Schema\[[\d.]+\]/, "Schema[#{ActiveRecord::Migration.current_version}]"))
      file.close
    end
  end

  after do
    File.delete(schema_file.path)
    with_connection("postgres") { |connection| connection.exec("DROP DATABASE IF EXISTS #{database}") }
  end

  # Outside the example's transaction, where a database can be dropped.
  def with_connection(dbname)
    config = ActiveRecord::Base.connection_db_config.configuration_hash
    connection = PG.connect(dbname:, host: config[:host], port: config[:port], user: config[:username], password: config[:password])
    yield connection
  ensure
    connection&.close
  end

  %w[db:setup db:prepare].each do |task|
    it "has the admin models available in #{task}" do
      env = {"TEST_ENV_NUMBER" => env_number, "RAILS_ENV" => "test", "SCHEMA" => schema_file.path}
      output, status = Open3.capture2e(env, "bin/rails", task, chdir: Rails.root.to_s)
      expect(status).to be_success, output

      models = with_connection(database) { |connection| connection.exec("SELECT DISTINCT ar_model_name FROM ct_permissions").column_values(0) }
      expect(models).to include(*Catalyst.config.included_models.map(&:to_s))
    end
  end
end

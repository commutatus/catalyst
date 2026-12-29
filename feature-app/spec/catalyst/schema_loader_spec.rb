require "rails_helper"

RSpec.describe Catalyst::SchemaLoader do
  let(:tasks) { ActiveRecord::Tasks::DatabaseTasks }
  let(:config) { ActiveRecord::Base.connection_db_config }

  before do
    allow(tasks).to receive(:load_schema)
    allow(tasks).to receive(:with_temporary_connection) { |_config, &block| block.call(ActiveRecord::Base.connection) }
  end

  def with_schema(content)
    Tempfile.create(["schema", ".rb"]) do |file|
      file.write(content)
      file.flush
      allow(tasks).to receive(:schema_dump_path).and_return(file.path)
      yield
    end
  end

  it "loads a schema whose tables are all missing" do
    with_schema(%(create_table "solid_missing_entries", force: :cascade do |t|\nend\n)) { described_class.load_missing! }

    expect(tasks).to have_received(:load_schema).with(config)
  end

  it "never reloads a schema that has some of its tables, because that would drop them" do
    with_schema(%(create_table "users", force: :cascade\ncreate_table "added_later", force: :cascade\n)) { described_class.load_missing! }

    expect(tasks).not_to have_received(:load_schema)
  end
end

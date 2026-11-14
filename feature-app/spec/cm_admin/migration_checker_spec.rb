# spec/cm_admin/migration_checker_spec.rb
require "rails_helper"

RSpec.describe CmAdmin::MigrationChecker do
  describe ".find_pending_changes" do
    let(:migrations_path) { Dir.mktmpdir }

    after { FileUtils.remove_entry(migrations_path) }

    def write_template(name, content)
      File.write(File.join(migrations_path, "#{name}.tt"), content)
    end

    def pending_migrations
      described_class.send(:find_pending_changes, migrations_path)
    end

    it "ignores rollback operations when the forward migration is applied" do
      write_template "add_example_column", <<~RUBY
        class AddExampleColumn < ActiveRecord::Migration[8.1]
          def up
            add_column :users, :name, :string unless column_exists?(:users, :name)
            remove_column :users, :description if column_exists?(:users, :description)
          end

          def down
            add_column :users, :description, :text unless column_exists?(:users, :description)
            remove_column :users, :name if column_exists?(:users, :name)
          end
        end
      RUBY

      allow(described_class).to receive(:table_exists?).and_return(true)
      allow(described_class).to receive(:column_exists?).with("users", "name").and_return(true)
      allow(described_class).to receive(:column_exists?).with("users", "description").and_return(false)

      expect(pending_migrations).to eq([])
    end

    it "flags a pending forward migration" do
      write_template "create_missing_table", <<~RUBY
        class CreateMissingTable < ActiveRecord::Migration[8.1]
          def change
            create_table :cm_missing_table do |t|
              t.string :name

              t.timestamps
            end
          end
        end
      RUBY

      allow(described_class).to receive(:table_exists?).and_return(false)

      expect(pending_migrations).to eq(["create_missing_table"])
    end

    it "does not flag a template whose forward migration is fully applied" do
      write_template "add_applied_column", <<~RUBY
        class AddAppliedColumn < ActiveRecord::Migration[8.1]
          def change
            add_column :users, :email, :string unless column_exists?(:users, :email)
          end
        end
      RUBY

      allow(described_class).to receive(:table_exists?).and_return(true)
      allow(described_class).to receive(:column_exists?).with("users", "email").and_return(true)

      expect(pending_migrations).to eq([])
    end
  end

  describe ".find_pending_changes with the bundled templates" do
    before { allow(described_class).to receive(:table_exists?).and_return(false) }

    it "does not flag templates superseded by a later migration" do
      pending_migrations = described_class.send(:find_pending_changes)

      expect(pending_migrations).not_to include("create_cm_index_preferences")
      expect(pending_migrations).to include("create_cm_comments")
    end
  end

  describe ".forward_migration_body" do
    it "extracts the up body and excludes the down section" do
      content = <<~RUBY
        class Example < ActiveRecord::Migration[8.1]
          def up
            add_column :users, :name, :string
          end

          def down
            remove_column :users, :name
          end
        end
      RUBY

      expect(described_class.send(:forward_migration_body, content)).to eq("    add_column :users, :name, :string\n")
    end

    it "extracts the change body when there is no up method" do
      content = <<~RUBY
        class Example < ActiveRecord::Migration[8.1]
          def change
            create_table :examples do |t|
              t.string :name

              t.timestamps
            end
          end
        end
      RUBY

      body = described_class.send(:forward_migration_body, content)
      expect(body).to include("create_table :examples")
      expect(body).not_to include("down")
    end

    it "returns the full content when no up or change method is present" do
      content = "add_column :users, :name, :string\n"

      expect(described_class.send(:forward_migration_body, content)).to eq(content)
    end
  end
end

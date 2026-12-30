require "rails_helper"
require "tmpdir"

RSpec.describe Catalyst::Upgrade::MigrationChecker do
  describe ".pending_migrations" do
    let(:migrate_dir) { Dir.mktmpdir }

    after { FileUtils.remove_entry(migrate_dir) }

    it "excludes templates the app already has a migration file for" do
      allow(described_class).to receive(:check_operation).and_return(true)
      File.write(File.join(migrate_dir, "20200101000000_create_ct_user_groups.rb"), "# existing")
      File.write(File.join(migrate_dir, "20200101000000_create_ct_page_views.rb"), "# existing")

      pending = described_class.pending_migrations(migrate_dir: migrate_dir)

      expect(pending).not_to include("create_ct_user_groups", "ct_page_view")
      expect(pending).to include("create_otp_requests")
    end

    it "includes templates with unapplied operations and no migration file" do
      allow(described_class).to receive(:check_operation).and_return(true)

      pending = described_class.pending_migrations(migrate_dir: migrate_dir)

      expect(pending).to include("create_otp_requests", "create_ct_user_groups", "ct_page_view")
    end

    it "excludes renamed templates when the app has the pre-rename migration file" do
      allow(described_class).to receive(:check_operation).and_return(true)
      File.write(File.join(migrate_dir, "20200101000000_create_cm_cron_jobs.rb"), "# existing")

      expect(described_class.pending_migrations(migrate_dir: migrate_dir)).not_to include("migrate_ct_cron_jobs")
    end

    it "excludes templates whose operations are already applied, even without a file" do
      allow(described_class).to receive(:check_operation).and_return(false)

      expect(described_class.pending_migrations(migrate_dir: migrate_dir)).to be_empty
    end

    context "against the test database schema" do
      it "skips templates whose tables and columns already exist" do
        expect(described_class.pending_migrations(migrate_dir: migrate_dir))
          .not_to include("create_otp_requests", "create_ct_user_groups", "create_join_table_ct_role_ct_user_group")
      end

      it "ignores operations in down so applied migrations are not reported" do
        expect(described_class.pending_migrations(migrate_dir: migrate_dir))
          .not_to include("add_name_to_api_token", "remove_status_from_api_token", "ct_page_view")
      end

      it "reports a template whose columns are missing" do
        allow(ActiveRecord::Base.connection).to receive(:column_exists?).and_call_original
        allow(ActiveRecord::Base.connection).to receive(:column_exists?)
          .with("ct_webhook_events", "recipient_type").and_return(false)

        expect(described_class.pending_migrations(migrate_dir: migrate_dir))
          .to include("add_recipient_to_ct_webhook_events")
      end

      it "reports a rename_table template while the old table still exists" do
        allow(ActiveRecord::Base.connection).to receive(:table_exists?).and_call_original
        allow(ActiveRecord::Base.connection).to receive(:table_exists?).with("file_imports").and_return(true)
        allow(ActiveRecord::Base.connection).to receive(:table_exists?).with("ct_file_imports").and_return(false)

        expect(described_class.pending_migrations(migrate_dir: migrate_dir))
          .to include("rename_file_import_and_export_tables")
      end
    end

    context "with superseded templates" do
      it "lets the rename handle apps that still have file_imports/file_exports" do
        connection = ActiveRecord::Base.connection
        allow(connection).to receive(:table_exists?).and_call_original
        allow(connection).to receive(:table_exists?).with("file_imports").and_return(true)
        allow(connection).to receive(:table_exists?).with("file_exports").and_return(true)
        allow(connection).to receive(:table_exists?).with("ct_file_imports").and_return(false)
        allow(connection).to receive(:table_exists?).with("ct_file_exports").and_return(false)

        pending = described_class.pending_migrations(migrate_dir: migrate_dir)

        expect(pending).to include("rename_file_import_and_export_tables")
        expect(pending).not_to include("create_ct_file_imports", "migrate_file_exports")
      end

      it "excludes create_ct_index_preferences once ct_page_view has replaced the table" do
        expect(described_class.pending_migrations(migrate_dir: migrate_dir))
          .not_to include("create_ct_index_preferences")
      end
    end

    context "when the schema cannot be read" do
      before do
        allow(ActiveRecord::Base.connection).to receive(:table_exists?)
          .and_raise(ActiveRecord::ConnectionNotEstablished)
      end

      it "treats operations as applied for the boot warning" do
        expect(described_class.pending_migrations(migrate_dir: migrate_dir)).to be_empty
      end

      it "raises when strict" do
        expect { described_class.pending_migrations(migrate_dir: migrate_dir, strict: true) }
          .to raise_error(ActiveRecord::ConnectionNotEstablished)
      end
    end
  end

  describe ".install_order" do
    it "puts templates after the templates creating the tables their foreign keys reference" do
      order = described_class.install_order(%w[
        create_ct_bot_artifacts create_ct_bot_messages create_ct_bot_conversations
        migrate_ct_cron_job_logs migrate_ct_cron_jobs
        migrate_ct_support_ticket_employees migrate_ct_support_tickets
      ])

      expect(order.index("create_ct_bot_conversations")).to be < order.index("create_ct_bot_messages")
      expect(order.index("create_ct_bot_messages")).to be < order.index("create_ct_bot_artifacts")
      expect(order.index("migrate_ct_cron_jobs")).to be < order.index("migrate_ct_cron_job_logs")
      expect(order.index("migrate_ct_support_tickets")).to be < order.index("migrate_ct_support_ticket_employees")
    end

    it "puts templates after the templates creating the tables they insert into" do
      expect(described_class.install_order(%w[form_draft migrate_ct_cron_jobs])).to eq(%w[migrate_ct_cron_jobs form_draft])
    end

    it "keeps the given order for templates without dependencies between them" do
      expect(described_class.install_order(%w[create_otp_requests create_ct_user_groups does_not_exist]))
        .to eq(%w[create_otp_requests create_ct_user_groups does_not_exist])
    end

    it "orders every pending template on an empty schema" do
      allow(described_class).to receive(:check_operation).and_return(true)
      migrate_dir = Dir.mktmpdir

      pending = described_class.pending_migrations(migrate_dir: migrate_dir)

      expect(pending.index("migrate_ct_cron_jobs")).to be < pending.index("migrate_ct_cron_job_logs")
    ensure
      FileUtils.remove_entry(migrate_dir)
    end
  end

  describe ".check_pending_migrations!" do
    it "lists pending migrations with the install hint in development" do
      allow(Rails.env).to receive(:development?).and_return(true)
      allow(described_class).to receive(:pending_migrations).and_return(["create_otp_requests"])

      expect { described_class.check_pending_migrations! }
        .to output(/- create_otp_requests.*rails catalyst:install_migrations/m).to_stdout
    end

    it "stays silent while generators, db: tasks or catalyst:install_migrations run" do
      allow(Rails.env).to receive(:development?).and_return(true)
      allow(Catalyst::Engine).to receive(:excluded_process_running?).and_return(true)
      allow(described_class).to receive(:pending_migrations).and_return(["create_otp_requests"])

      expect { described_class.check_pending_migrations! }.not_to output.to_stdout
    end

    it "stays silent outside development" do
      expect { described_class.check_pending_migrations! }.not_to output.to_stdout
    end
  end
end

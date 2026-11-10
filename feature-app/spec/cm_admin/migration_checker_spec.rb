require "rails_helper"
require "tmpdir"

RSpec.describe CmAdmin::MigrationChecker do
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

    it "excludes templates whose operations are already applied, even without a file" do
      allow(described_class).to receive(:check_operation).and_return(false)

      expect(described_class.pending_migrations(migrate_dir: migrate_dir)).to be_empty
    end
  end

  describe ".check_pending_migrations!" do
    it "lists pending migrations with the install hint in development" do
      allow(Rails.env).to receive(:development?).and_return(true)
      allow(described_class).to receive(:pending_migrations).and_return(["create_otp_requests"])

      expect { described_class.check_pending_migrations! }
        .to output(/- create_otp_requests.*rails cm_admin:install_migrations/m).to_stdout
    end

    it "stays silent outside development" do
      expect { described_class.check_pending_migrations! }.not_to output.to_stdout
    end
  end
end

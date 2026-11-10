require "rails_helper"
require "tmpdir"

RSpec.describe CmAdmin::MigrationInstaller do
  let(:migrate_dir) { Dir.mktmpdir }

  after { FileUtils.remove_entry(migrate_dir) }

  describe ".install" do
    it "renders the template into a migration file named after its class" do
      generated = described_class.install(["create_ct_user_groups"], migrate_dir)

      expect(generated.length).to eq(1)
      expect(File.basename(generated.first)).to match(/\A\d{14}_create_ct_user_groups\.rb\z/)

      content = File.read(generated.first)
      expect(content).to include("class CreateCtUserGroups < ActiveRecord::Migration[")
      expect(content).not_to include("<%=")
    end

    it "uses the migration class name when it differs from the template name" do
      generated = described_class.install(["ct_page_view"], migrate_dir)

      expect(File.basename(generated.first)).to match(/\A\d{14}_create_ct_page_views\.rb\z/)
    end

    it "generates incrementing versions so migrations keep the pending order" do
      generated = described_class.install(%w[create_ct_user_groups create_otp_requests], migrate_dir)

      versions = generated.map { |path| File.basename(path).split("_").first.to_i }
      expect(versions).to eq(versions.sort)
      expect(versions.uniq.length).to eq(2)
    end

    it "skips migrations already present in db/migrate" do
      File.write(File.join(migrate_dir, "20200101000000_create_ct_user_groups.rb"), "# existing")

      expect(described_class.install(["create_ct_user_groups"], migrate_dir)).to be_empty
      expect(Dir.children(migrate_dir)).to eq(["20200101000000_create_ct_user_groups.rb"])
    end

    it "skips templates that need generator-specific context" do
      generated = nil
      expect do
        generated = described_class.install(["add_audit_metadata_to_versions"], migrate_dir)
      end.to output(/skipping add_audit_metadata_to_versions/).to_stderr
      expect(generated).to be_empty
    end

    it "ignores unknown template names" do
      expect(described_class.install(["does_not_exist"], migrate_dir)).to be_empty
    end
  end

  describe ".install_pending!" do
    it "installs only the migrations the checker reports as pending" do
      allow(CmAdmin::MigrationChecker).to receive(:pending_migrations).and_return(["create_otp_requests"])

      generated = described_class.install_pending!(migrate_dir)

      expect(generated.length).to eq(1)
      expect(File.basename(generated.first)).to match(/\A\d{14}_create_otp_requests\.rb\z/)
    end
  end
end

RSpec.describe CmAdmin::MigrationChecker do
  describe ".pending_migrations" do
    let(:migrate_dir) { Dir.mktmpdir }

    after { FileUtils.remove_entry(migrate_dir) }

    it "excludes templates the app already has a migration file for" do
      File.write(File.join(migrate_dir, "20200101000000_create_ct_user_groups.rb"), "# existing")
      File.write(File.join(migrate_dir, "20200101000000_create_ct_page_views.rb"), "# existing")

      pending = described_class.pending_migrations(migrate_dir: migrate_dir)

      expect(pending).not_to include("create_ct_user_groups", "ct_page_view")
      expect(pending).to include("create_otp_requests")
    end

    it "includes every template the app has no migration file for" do
      pending = described_class.pending_migrations(migrate_dir: migrate_dir)

      expect(pending).to include("create_otp_requests", "create_ct_user_groups", "ct_page_view")
    end
  end
end

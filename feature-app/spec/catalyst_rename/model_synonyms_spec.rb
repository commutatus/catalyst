require "rails_helper"

# Phase 0 spike for the Catalyst rename (see spec/catalyst_rename/README.md).
#
# Ruby-level synonyms for renamed models and columns: the real class is the new name (CtSpikeRole)
# and the old one (CmSpikeRole) is a constant alias, the shape of `app/models/cm_role.rb` holding
# `CmRole = CtRole`. The spike checks what still resolves through the alias, and what does not:
# polymorphic `*_type` values, GlobalIDs and job classes stored in Redis, column aliases and
# association aliases.
#
# The tables are created inside the example's transaction and rolled back afterwards.
RSpec.describe "Catalyst rename: model, column and class-name synonyms" do
  let(:connection) { ActiveRecord::Base.connection }

  before do
    connection.create_table(:spike_roles) { |t| t.string :name }
    connection.create_table(:spike_notes) do |t|
      t.string :notable_type
      t.bigint :notable_id
      t.string :body
    end
    connection.create_table(:spike_permissions) do |t|
      t.bigint :cm_role_id, null: false
      t.string :action_name
    end

    stub_const("CtSpikeRole", Class.new(ApplicationRecord) do
      self.table_name = "spike_roles"
      has_many :notes, as: :notable, class_name: "SpikeNote"
    end)
    stub_const("CmSpikeRole", CtSpikeRole)

    stub_const("SpikeNote", Class.new(ApplicationRecord) do
      self.table_name = "spike_notes"
      belongs_to :notable, polymorphic: true
    end)

    stub_const("SpikePermission", Class.new(ApplicationRecord) do
      self.table_name = "spike_permissions"
      alias_attribute :ct_role_id, :cm_role_id
      belongs_to :ct_role, class_name: "CtSpikeRole", foreign_key: :cm_role_id
      belongs_to :cm_role, class_name: "CtSpikeRole", foreign_key: :cm_role_id
    end)
  end

  after do
    [CtSpikeRole, SpikeNote, SpikePermission].each(&:reset_column_information)
    connection.schema_cache.clear!
  end

  let(:role) { CtSpikeRole.create!(name: "Admin") }

  describe "constant alias for a renamed model" do
    it "is the same class, reporting its new name" do
      expect(CmSpikeRole).to equal(CtSpikeRole)
      expect(CmSpikeRole.find(role.id)).to eq(role)
      expect(CmSpikeRole.name).to eq("CtSpikeRole")
    end

    it "changes everything Rails derives from the class name" do
      model_name = CmSpikeRole.model_name

      # Form params (`cm_role[name]`), i18n keys (`activerecord.models.cm_role`) and
      # cm-admin's routes (`/cm_admin/cm_roles`, `cm_index_cm_role_path`) all move.
      expect(model_name.param_key).to eq("ct_spike_role")
      expect(model_name.i18n_key).to eq(:ct_spike_role)
      expect(CmSpikeRole.name.tableize).to eq("ct_spike_roles")
    end
  end

  describe "polymorphic *_type columns" do
    def insert_legacy_note
      connection.execute(<<~SQL)
        INSERT INTO spike_notes (notable_type, notable_id, body) VALUES ('CmSpikeRole', #{role.id}, 'legacy')
      SQL
      SpikeNote.find_by!(body: "legacy")
    end

    it "writes the new class name on new rows" do
      note = SpikeNote.create!(notable: role, body: "new")

      expect(note.notable_type).to eq("CtSpikeRole")
    end

    it "resolves a legacy type through the constant alias with no extra code" do
      expect(insert_legacy_note.notable).to eq(role)
    end

    it "misses legacy rows when querying from the parent side, until they are backfilled" do
      insert_legacy_note
      SpikeNote.create!(notable: role, body: "new")

      expect(role.notes.pluck(:body)).to contain_exactly("new")
    end

    it "finds every row if the model keeps writing its old polymorphic name until the backfill" do
      CtSpikeRole.define_singleton_method(:polymorphic_name) { "CmSpikeRole" }
      insert_legacy_note
      note = SpikeNote.create!(notable: role, body: "new")

      expect(note.notable_type).to eq("CmSpikeRole")
      expect(role.notes.pluck(:body)).to contain_exactly("legacy", "new")
    end

    it "breaks unbackfilled rows once the alias is removed, unless polymorphic_class_for maps them" do
      note = insert_legacy_note
      hide_const("CmSpikeRole")

      expect { SpikeNote.find(note.id).notable }.to raise_error(NameError)

      SpikeNote.define_singleton_method(:polymorphic_class_for) do |name|
        (name == "CmSpikeRole") ? CtSpikeRole : super(name)
      end
      expect(SpikeNote.find(note.id).notable).to eq(role)
    end
  end

  describe "class names stored outside the database" do
    it "locates a legacy GlobalID, as in queued Sidekiq and Active Job arguments" do
      legacy_gid = "gid://#{GlobalID.app}/CmSpikeRole/#{role.id}"

      expect(GlobalID::Locator.locate(legacy_gid)).to eq(role)
      expect(role.to_global_id.to_s).to include("/CtSpikeRole/")
    end

    it "deserialises a queued job whose class was renamed" do
      stub_const("CtSpikeJob", Class.new(ActiveJob::Base) { def perform(record) = record })
      stub_const("CmSpikeJob", CtSpikeJob)
      payload = CtSpikeJob.new(role).serialize.merge("job_class" => "CmSpikeJob")

      job = ActiveJob::Base.deserialize(payload)
      job.send(:deserialize_arguments_if_needed)

      expect(job).to be_a(CtSpikeJob)
      expect(job.arguments).to eq([role])
    end
  end

  describe "alias_attribute for a renamed column" do
    it "supports reads, writes and the common query methods" do
      permission = SpikePermission.create!(ct_role_id: role.id, action_name: "index")

      expect(permission.cm_role_id).to eq(role.id)
      expect(SpikePermission.where(ct_role_id: role.id)).to contain_exactly(permission)
      expect(SpikePermission.find_by(ct_role_id: role.id)).to eq(permission)
      expect(SpikePermission.pluck(:ct_role_id)).to eq([role.id])
      expect(SpikePermission.order(:ct_role_id).to_a).to eq([permission])
      expect(SpikePermission.group(:ct_role_id).count).to eq(role.id => 1)
      expect(permission.saved_changes).to include("cm_role_id")
    end

    it "is also honoured by update_all and insert_all" do
      other = CtSpikeRole.create!(name: "Other")
      SpikePermission.create!(ct_role_id: role.id, action_name: "index")

      SpikePermission.update_all(ct_role_id: other.id)
      SpikePermission.insert_all([{ct_role_id: other.id, action_name: "show"}])

      expect(SpikePermission.where(cm_role_id: other.id).count).to eq(2)
    end
  end

  describe "two associations on one foreign key" do
    it "lets old and new association names be used interchangeably" do
      permission = SpikePermission.create!(ct_role: role, action_name: "index")

      expect(permission.cm_role).to eq(role)
      expect(SpikePermission.where(cm_role: role)).to contain_exactly(permission)
      expect(SpikePermission.joins(:ct_role).where(spike_roles: {name: "Admin"})).to contain_exactly(permission)
      expect(SpikePermission.includes(:cm_role).first.cm_role).to eq(role)
    end
  end
end

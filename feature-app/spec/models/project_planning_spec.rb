require "rails_helper"

RSpec.describe "Project planning models" do
  describe Project do
    it "requires a unique case-insensitive project name" do
      FactoryBot.create(:project, name: "Website launch")
      record = FactoryBot.build(:project, name: "website launch")
      expect(record).not_to be_valid
      expect(record.errors[:name]).to be_present
      expect(FactoryBot.build(:project, name: nil)).not_to be_valid
    end

    it "validates the timeline and numeric fields" do
      record = FactoryBot.build(:project, ends_on: Date.yesterday, budget_amount: -1, team_capacity: -1)
      expect(record).not_to be_valid
      expect(record.errors.attribute_names).to include(:ends_on, :budget_amount, :team_capacity)
    end

    it "normalizes, validates, and uniquely stores contact email" do
      record = FactoryBot.create(:project, contact_email: "SPONSOR@EXAMPLE.COM")
      expect(record.reload.contact_email).to eq("sponsor@example.com")
      expect(FactoryBot.build(:project, contact_email: "sponsor@example.com")).not_to be_valid
      expect(FactoryBot.build(:project, contact_email: "not-an-email")).not_to be_valid
    end

    it "creates nested tasks and removes them through nested attributes" do
      record = FactoryBot.create(:project, tasks_attributes: [{title: "Design checkout"}])
      task = record.tasks.first
      expect(task.formatted_id).to eq("TASK - #{task.id}")
      record.update!(tasks_attributes: [{id: task.id, _destroy: "1"}])
      expect(record.reload.tasks).to be_empty
    end

    it "removes blank entries from multi-select values" do
      record = FactoryBot.create(:project, focus_areas: ["", "design", "design"])
      expect(record.reload.focus_areas).to eq(["design"])
    end
  end

  describe Task do
    it "supports many users per task and many tasks per user" do
      first, second = FactoryBot.create_list(:user, 2)
      task = FactoryBot.create(:task, users: [first, second])
      other = FactoryBot.create(:task, users: [first])
      expect(task.reload.users).to contain_exactly(first, second)
      expect(first.tasks).to contain_exactly(task, other)
    end

    it "requires a unique title within each project" do
      task = FactoryBot.create(:task, title: "Release readiness")
      expect(FactoryBot.build(:task, project: task.project, title: "release readiness")).not_to be_valid
      expect(FactoryBot.build(:task, title: "Release readiness")).to be_valid
    end

    it "validates task dates, estimates, and notification email" do
      record = FactoryBot.build(:task, due_on: Date.yesterday, estimated_hours: -2, effort_points: -1, notification_email: "invalid")
      expect(record).not_to be_valid
      expect(record.errors.attribute_names).to include(:due_on, :estimated_hours, :effort_points, :notification_email)
    end

    it "normalizes notification emails and prevents duplicates" do
      FactoryBot.create(:task, notification_email: "TASK@EXAMPLE.COM")
      record = FactoryBot.build(:task, notification_email: "task@example.com")
      expect(record).not_to be_valid
      expect(record.errors[:notification_email]).to be_present
    end

    it "removes assignments when a task is destroyed without removing users" do
      record = FactoryBot.create(:task, users: [FactoryBot.create(:user)])
      user = record.users.first
      record.destroy!
      expect(TaskAssignment.where(task_id: record.id)).to be_empty
      expect(User.exists?(user.id)).to be true
    end
  end

  describe TaskAssignment do
    it "prevents duplicate user assignments" do
      assignment = FactoryBot.create(:task_assignment)
      expect(FactoryBot.build(:task_assignment, task: assignment.task, user: assignment.user)).not_to be_valid
    end
  end

  describe Profile do
    it "allows only one profile per user" do
      record = FactoryBot.create(:profile)
      expect(record.user.profile).to eq(record)
      expect(FactoryBot.build(:profile, user: record.user)).not_to be_valid
    end

    it "rejects future birth dates and invalid time zones" do
      record = FactoryBot.build(:profile, birth_date: Date.tomorrow, time_zone: "Invalid")
      expect(record).not_to be_valid
      expect(record.errors.attribute_names).to include(:birth_date, :time_zone)
    end

    it "normalizes and validates alternate email" do
      record = FactoryBot.create(:profile, alternate_email: "PERSON@EXAMPLE.COM")
      expect(record.reload.alternate_email).to eq("person@example.com")
      expect(FactoryBot.build(:profile, alternate_email: "person@example.com")).not_to be_valid
      expect(FactoryBot.build(:profile, alternate_email: "invalid")).not_to be_valid
    end
  end

  it "seeds complete project examples without duplicating records on rerun" do
    seed_file = Rails.root.join("db/seeds/project_planning.rb")
    load seed_file
    counts = [Project.count, Task.count, Profile.count, TaskAssignment.count, ActiveStorage::Attachment.count]
    load seed_file
    expect([Project.count, Task.count, Profile.count, TaskAssignment.count, ActiveStorage::Attachment.count]).to eq(counts)
    project = Project.find_by!(name: "Atlas customer portal")
    expect(project.tasks.size).to eq(2)
    expect(project.brief).to be_attached
    expect(project.resources).to be_attached
    expect(project.objectives.to_plain_text).to be_present
    expect(project.tasks.first.users).to be_present
  end

  [Project, Task].each do |model|
    it "tracks #{model.name} status changes and the acting user" do
      actor = FactoryBot.create(:user)
      Current.set(user: actor) do
        record = FactoryBot.create(model.model_name.singular.to_sym)
        status = model.statuses.keys.second
        record.update!(status:)
        expect(record.reload.status_change_log).to include("#{status}_by" => actor.id)
        expect(record.status_change_log["#{status}_at"]).to be_present
        expect(record.created_by).to eq(actor)
        expect(record.updated_by).to eq(actor)
        expect(record.formatted_id).to be_present
      end
    end
  end
end

require "rails_helper"

RSpec.describe "Project planning admin", type: :request do
  include Warden::Test::Helpers

  let(:user) { FactoryBot.create(:admin_user) }
  let(:project) { FactoryBot.create(:project, name: "Customer workspace") }

  before { login_as(user, scope: :user) }

  it "renders project and task forms with every supported input type" do
    [Project, Task].each do |model|
      get "/catalyst/#{model.model_name.route_key}/new"
      expect(response).to have_http_status(:ok)
      config = Catalyst::Model.find_by(name: model.name)
      fields = config.available_fields[:new].flat_map do |section|
        section.section_fields.filter_map { |entry| entry[:object] if entry[:object].is_a?(Catalyst::Models::FormField) }
      end
      expect(fields.map(&:input_type).uniq).to match_array(Catalyst::DslConstants::INPUT_TYPES)
    end
  end

  it "creates a project and nested tasks including custom inputs and user assignments" do
    assignee = FactoryBot.create(:user)
    post "/catalyst/projects", params: {project: {
      name: "Accessible account portal", budget_amount: "12000.50", team_capacity: "4",
      contact_email: "SPONSOR@EXAMPLE.COM", focus_areas: ["", "design"], compliance_checks: ["privacy"],
      starts_on: "2026-12-01", ends_on: "2027-03-01", intake_reference: "INTAKE-PORTAL", reporting_region: "europe", review_on: "2027-01-10",
      tasks_attributes: {"0" => {title: "Prototype sign in", workstream: "design", user_ids: ["", assignee.id],
                                 deliverable_formats: ["", "prototype"], required_checks: ["peer_review"],
                                 external_ticket: "PORTAL-101", support_window: "business_hours", follow_up_on: "2027-01-15",
                                 instructions: "Include keyboard navigation", acceptance_criteria: "<p>Accessible form</p>"}}
    }}

    created = Project.find_by!(name: "Accessible account portal")
    expect(response).to redirect_to("/catalyst/projects/#{created.id}")
    expect(created).to have_attributes(contact_email: "sponsor@example.com", focus_areas: ["design"], intake_reference: "INTAKE-PORTAL", reporting_region: "europe", review_on: Date.new(2027, 1, 10))
    task = created.tasks.sole
    expect(task).to have_attributes(deliverable_formats: ["prototype"], external_ticket: "PORTAL-101", support_window: "business_hours", follow_up_on: Date.new(2027, 1, 15))
    expect(task.users).to contain_exactly(assignee)
    expect(task.acceptance_criteria.to_plain_text).to include("Accessible form")
  end

  it "saves single and multiple attachments on projects and nested tasks" do
    upload = -> { Rack::Test::UploadedFile.new(Rails.root.join("spec/support/fixtures/sample.pdf"), "application/pdf") }
    post "/catalyst/projects", params: {project: {name: "Launch documentation", brief: upload.call, resources: [upload.call],
                                                  tasks_attributes: {"0" => {title: "Review evidence", specification: upload.call, evidence_files: [upload.call]}}}}
    record = Project.find_by!(name: "Launch documentation")
    expect(record.brief).to be_attached
    expect(record.resources.count).to eq(1)
    expect(record.tasks.sole.specification).to be_attached
    expect(record.tasks.sole.evidence_files.count).to eq(1)
  end

  it "lists projects and shows tasks in the project tab" do
    task = FactoryBot.create(:task, project:, title: "Review onboarding")
    get "/catalyst/projects"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(project.name)
    get "/catalyst/projects/#{project.id}"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Tasks", project.name)
    get "/catalyst/projects/#{project.id}/tasks"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(task.title)
  end

  it "renders nested custom fields with their own row names and current values" do
    task = FactoryBot.create(:task, project:, external_ticket: "PORTAL-202", support_window: "extended_hours", follow_up_on: Date.new(2027, 1, 12))
    get "/catalyst/projects/#{project.id}/edit"
    expect(response).to have_http_status(:ok)
    html = Nokogiri::HTML(response.body)
    %w[external_ticket support_window follow_up_on].each do |attribute|
      expect(html.css("[name='project[tasks_attributes][#{task.id}][#{attribute}]']")).to be_present
    end
    expect(response.body).to include("PORTAL-202")
    expect(html.css('[data-select-unique-value="true"]').size).to be >= 3
  end

  it "updates and removes nested tasks" do
    task = FactoryBot.create(:task, project:)
    patch "/catalyst/projects/#{project.id}", params: {project: {summary: "Revised scope", tasks_attributes: {"0" => {id: task.id, title: "Revised milestone"}}}}
    expect(project.reload.summary).to eq("Revised scope")
    expect(task.reload.title).to eq("Revised milestone")
    patch "/catalyst/projects/#{project.id}", params: {project: {tasks_attributes: {"0" => {id: task.id, _destroy: "1"}}}}
    expect(project.reload.tasks).to be_empty
  end

  it "supports standalone task CRUD and assigned-user tabs" do
    post "/catalyst/tasks", params: {task: {project_id: project.id, title: "Prepare release notes", user_ids: [user.id]}}
    task = project.tasks.sole
    expect(response).to redirect_to("/catalyst/tasks/#{task.id}")
    ["/catalyst/tasks", "/catalyst/tasks/#{task.id}", "/catalyst/tasks/#{task.id}/edit", "/catalyst/tasks/#{task.id}/users"].each do |path|
      get path
      expect(response).to have_http_status(:ok)
    end
    patch "/catalyst/tasks/#{task.id}", params: {task: {estimated_hours: "6.5", external_ticket: "RELEASE-42"}}
    expect(task.reload).to have_attributes(estimated_hours: 6.5, external_ticket: "RELEASE-42")
    expect { delete "/catalyst/tasks/#{task.id}" }.to change(Task, :count).by(-1)
  end

  it "fetches assignment and related-project options with the form record context" do
    assignee = FactoryBot.create(:user, first_name: "Rowan", last_name: "Planner")
    config = Catalyst::Models::FetchConfig.new(model: "User", scope_name: :task_assignment_options, title_method: :full_name).with_object(Task.new)
    get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "Rowan"}
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include([assignee.full_name, assignee.id])

    config = Catalyst::Models::FetchConfig.new(model: "Project", scope_name: :planning_options).with_object(project)
    get "/catalyst/fetch_options", params: {config: config.signed_payload, search: "workspace"}
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include([project.name, project.id])
  end

  it "matches full names and individual words in remote user selectors" do
    assignee = FactoryBot.create(:user, first_name: "Rowan", last_name: "Planner")
    [Task.new, Profile.new].each do |record|
      config = Catalyst::Models::FetchConfig.new(model: "User", scope_name: :task_assignment_options, title_method: :full_name).with_object(record)
      ["Rowan Planner", "planner rowan", "Rowan", assignee.email].each do |search|
        get "/catalyst/fetch_options", params: {config: config.signed_payload, search:}
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include([assignee.full_name, assignee.id])
      end
    end
  end

  it "supports user profile CRUD" do
    post "/catalyst/profiles", params: {profile: {user_id: user.id, job_title: "Release manager", alternate_email: "MANAGER@EXAMPLE.COM"}}
    profile = user.reload.profile
    expect(profile).to be_present
    expect(profile.alternate_email).to eq("manager@example.com")
    ["/catalyst/profiles", "/catalyst/profiles/#{profile.id}", "/catalyst/profiles/#{profile.id}/edit", "/catalyst/profiles/new"].each do |path|
      get path
      expect(response).to have_http_status(:ok)
    end
    patch "/catalyst/profiles/#{profile.id}", params: {profile: {job_title: "Delivery manager"}}
    expect(profile.reload.job_title).to eq("Delivery manager")
    expect { delete "/catalyst/profiles/#{profile.id}" }.to change(Profile, :count).by(-1)
  end

  it "destroys projects and their tasks without deleting assigned users" do
    FactoryBot.create(:task, project:, users: [user])
    expect { delete "/catalyst/projects/#{project.id}" }.to change(Project, :count).by(-1).and change(Task, :count).by(-1)
    expect(User.exists?(user.id)).to be true
  end

  it "requires permissions for the new admin screens" do
    other = FactoryBot.create(:user)
    login_as(other, scope: :user)
    %w[projects tasks profiles].each do |resource|
      get "/catalyst/#{resource}"
      expect(response).to redirect_to("/catalyst/access-denied")
    end
  end
end

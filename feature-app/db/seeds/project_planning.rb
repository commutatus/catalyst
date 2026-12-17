role = Catalyst::Role.find_or_create_by!(name: "Admin")
people = [
  ["alex.rivera@example.com", "Alex", "Rivera", "Product designer"],
  ["jordan.chen@example.com", "Jordan", "Chen", "Platform engineer"],
  ["sam.patel@example.com", "Sam", "Patel", "Quality engineer"]
].map do |email, first_name, last_name, job_title|
  user = User.find_or_create_by!(email:) do |record|
    record.first_name = first_name
    record.last_name = last_name
    record.ct_role = role
  end
  Profile.find_or_create_by!(user:) do |profile|
    profile.job_title = job_title
    profile.biography = "#{first_name} helps teams deliver accessible, reliable products."
    profile.birth_date = Date.new(1993, 6, 15)
    profile.time_zone = "UTC"
    profile.alternate_email = "#{first_name.downcase}.profile@example.com"
    profile.mobile_phone = "+1 202 555 010#{user.id % 10}"
  end
  user
end

projects = ["Atlas customer portal", "Beacon service rollout"].each_with_index.map do |name, index|
  project = Project.find_or_create_by!(name:) do |record|
    record.status = index.zero? ? :active : :planned
    record.team_capacity = 6 + index
    record.budget_amount = 45000 + index * 10000
    record.focus_areas = %w[discovery design delivery]
    record.compliance_checks = %w[security accessibility]
    record.starts_on = Date.current
    record.ends_on = Date.current + 60.days
    record.kickoff_at = 2.days.from_now.change(hour: 10)
    record.summary = "Deliver #{name.downcase} with clear milestones and a measurable launch checklist."
    record.objectives = "<p>Launch a dependable product with accessible journeys and documented operations.</p>"
    record.contact_email = "#{index.zero? ? "atlas" : "beacon"}.sponsor@example.com"
    record.contact_phone = "+1 202 555 011#{index}"
    record.notifications_enabled = true
    record.sponsor_acknowledged = index.zero?
    record.delivery_mode = "hybrid"
    record.billing_cycle = "milestone"
    record.theme_color = index.zero? ? "#2563eb" : "#9333ea"
    record.intake_reference = "INTAKE-#{index + 1}"
    record.reporting_region = "americas"
    record.review_on = Date.current + 14.days
    record.source_channel = "demo_seed"
  end
  unless project.brief.attached?
    project.brief.attach(io: StringIO.new("Delivery brief for #{name}"), filename: "project-brief.txt", content_type: "text/plain")
  end
  unless project.resources.attached?
    project.resources.attach(io: StringIO.new("Accessibility, security, and release readiness"), filename: "launch-checklist.txt", content_type: "text/plain")
  end

  [
    ["Map the onboarding journey", "research", ["report", "prototype"], [people.first], "high"],
    ["Build the account workspace", "engineering", ["api_specification", "checklist"], people.last(2), "normal"]
  ].each_with_index do |(title, workstream, formats, assignees, priority), position|
    task = project.tasks.find_or_create_by!(title:) do |record|
      record.status = position.zero? ? :in_progress : :backlog
      record.position = position + 1
      record.workstream = workstream
      record.deliverable_formats = formats
      record.users = assignees
      record.effort_points = position.zero? ? 3 : 8
      record.estimated_hours = position.zero? ? 12.5 : 32
      record.required_checks = %w[peer_review documentation]
      record.starts_on = Date.current + position.days
      record.due_on = Date.current + (7 + position * 7).days
      record.reminder_at = 3.days.from_now.change(hour: 9)
      record.instructions = "Coordinate the #{workstream} milestone and publish a clear handover."
      record.acceptance_criteria = "<p>The deliverables are reviewed, accessible, and linked to the launch checklist.</p>"
      record.notification_email = "project#{project.id}.task#{position + 1}@example.com"
      record.escalation_phone = "+1 202 555 012#{position}"
      record.is_billable = true
      record.approval_required = position.zero?
      record.priority = priority
      record.execution_mode = "paired"
      record.label_color = position.zero? ? "#16a34a" : "#ea580c"
      record.external_ticket = "DELIVERY-#{project.id}-#{position + 1}"
      record.support_window = "business_hours"
      record.follow_up_on = Date.current + 21.days
      record.capture_source = "demo_seed"
    end
    unless task.specification.attached?
      task.specification.attach(io: StringIO.new("Acceptance specification for #{title}"), filename: "task-specification.txt", content_type: "text/plain")
    end
    unless task.evidence_files.attached?
      task.evidence_files.attach(io: StringIO.new("Review evidence for #{title}"), filename: "review-evidence.txt", content_type: "text/plain")
    end
  end
  project
end
projects.each do |project|
  project.update!(related_project_ids: projects.reject { |other| other == project }.map(&:id)) if project.related_project_ids.empty?
end

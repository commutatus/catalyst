# This file should contain all the record creation needed to seed the database with its default values.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Examples:
#
#   movies = Movie.create([{ name: "Star Wars" }, { name: "Lord of the Rings" }])
#   Character.create(name: "Luke", movie: movies.first)

cm_role = CmRole.find_or_create_by!(name: "Admin")
models = %w[User CmRole Constant DemoForm LeaveRequest LeaveType Holiday EmployeeLeaveBalance
  CompensatoryLeaveCredit Job JobApplication].freeze
models.each do |model|
  cm_model = CmAdmin::Model.find_by(name: model)
  next if cm_model.blank?

  available_actions = cm_model.available_actions.map(&:name)
  available_actions.each do |action|
    permission = cm_role.cm_permissions.find_or_initialize_by(action_name: action, ar_model_name: model)
    permission.scope_name = "all"
    permission.save! if permission.new_record? || permission.changed?
  end
end

employee_role = CmRole.find_or_create_by!(name: "Employee") do |role|
  role.default_redirect_path = "/cm_admin/leave_requests"
end
employee_role.update!(default_redirect_path: "/cm_admin/leave_requests") unless
  employee_role.default_redirect_path == "/cm_admin/leave_requests"
employee_access = {
  "LeaveRequest" => {actions: %w[index show new cancel], scope: "user_only"},
  "LeaveType" => {actions: %w[index show], scope: "all"},
  "EmployeeLeaveBalance" => {actions: %w[index show], scope: "user_only"},
  "CompensatoryLeaveCredit" => {actions: %w[index show new], scope: "user_only"}
}
employee_permissions = employee_access.each_with_object({}) do |(model, access), permissions|
  cm_model = CmAdmin::Model.find_by(name: model)
  next if cm_model.blank?

  actions = cm_model.available_actions.map(&:name) - %w[create update]
  permissions[model] = actions.index_with do |action|
    if access[:actions].include?(action)
      {"is_checked" => "1", "scope_name" => access[:scope]}
    else
      {}
    end
  end
end
employee_role.update_permissions(employee_permissions)

User.find_or_create_by!(email: "test@commutatus.com", first_name: "Test", last_name: "User", cm_role:)

puts "<------------------- Creating Constants -------------------->"
filepath = "#{Rails.root}/imports/constant.csv"
CSV.foreach(filepath, headers: true) do |row|
  parent = Constant.find_by(name: row["parent_name"])
  if row["name"].present?
    constant = Constant.find_or_create_by(name: row["name"], constant_type: row["constant_type"])
    constant.update(parent: parent, short_code: row["short_code"])
  end
end

puts "<------------------- Creating Leave Management Examples -------------------->"
leave_user = User.find_or_create_by!(email: "taylor.morgan@example.com") do |user|
  user.first_name = "Taylor"
  user.last_name = "Morgan"
  user.cm_role = employee_role
end
annual_leave = LeaveType.find_or_create_by!(name: "Annual Leave") do |record|
  record.annual_quota = 20
  record.apply_before_days = 2
end
LeaveType.find_or_create_by!(name: "Compensatory Leave") do |record|
  record.is_compensatory = true
  record.expiry_days = 30
end
calendar_year = Constant.find_or_create_by!(name: Date.current.year.to_s, constant_type: :calendar_year)

EmployeeLeaveBalance.find_or_create_by!(
  user: leave_user, leave_type: annual_leave, calendar_year:
) { |balance| balance.total_credited = 20 }

request_date = Date.current + 7.days
request_date += 1.day while request_date.saturday? || request_date.sunday?
LeaveRequest.find_or_create_by!(user: leave_user, leave_type: annual_leave, start_date: request_date) do |request|
  request.end_date = request_date
  request.duration_type = :one_day
  request.reason = "Planned personal day"
end

CompensatoryLeaveCredit.find_or_create_by!(user: leave_user, earned_on: Date.current - 2.days) do |credit|
  credit.credit_value = 1.0
  credit.expires_on = Date.current + 28.days
  credit.reason = "Weekend release support"
end

puts "<------------------- Creating Job Management Examples -------------------->"
backend_job = Job.find_or_create_by!(title: "Backend Engineer") do |record|
  record.description = "Build and maintain the platform APIs."
  record.status = :open
end
backend_job.job_questions.find_or_create_by!(question: "Why do you want to join?")
backend_job.job_questions.find_or_create_by!(question: "Share your portfolio link") do |record|
  record.is_required = false
end

Job.find_or_create_by!(title: "Engineering Manager") do |record|
  record.description = "Draft listing pending headcount approval."
  record.status = :draft
end

Job.find_or_create_by!(title: "Site Reliability Engineer") do |record|
  record.description = "Filled earlier this year."
  record.status = :closed
end

application = JobApplication.find_or_initialize_by(job: backend_job, user: leave_user)
if application.new_record?
  answers = {
    "Why do you want to join?" => "I love building APIs.",
    "Share your portfolio link" => "https://example.com/portfolio"
  }
  backend_job.job_questions.each do |question|
    application.job_application_answers.build(job_question: question, answer: answers[question.question])
  end
  application.save!
end

puts "<------------------- Job Management Examples Created -------------------->"

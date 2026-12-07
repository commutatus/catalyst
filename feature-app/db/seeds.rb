# This file should contain all the record creation needed to seed the database with its default values.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Examples:
#
#   movies = Movie.create([{ name: "Star Wars" }, { name: "Lord of the Rings" }])
#   Character.create(name: "Luke", movie: movies.first)

ct_role = Catalyst::Role.find_or_create_by!(name: "Admin")
models = Catalyst.config.included_models.map(&:to_s)
models.each do |model|
  ct_model = Catalyst::Model.find_by(name: model)
  next if ct_model.blank?

  available_actions = ct_model.available_actions.map(&:name)
  available_actions.each do |action|
    permission = ct_role.ct_permissions.find_or_initialize_by(action_name: action, ar_model_name: model)
    permission.scope_name = "all"
    permission.save! if permission.new_record? || permission.changed?
  end
end

employee_role = Catalyst::Role.find_or_create_by!(name: "Employee") do |role|
  role.default_redirect_path = "/catalyst/leave_requests"
end
employee_role.update!(default_redirect_path: "/catalyst/leave_requests") unless
  employee_role.default_redirect_path == "/catalyst/leave_requests"
employee_access = {
  "LeaveRequest" => {actions: %w[index show new cancel], scope: "user_only"},
  "LeaveType" => {actions: %w[index show], scope: "all"},
  "EmployeeLeaveBalance" => {actions: %w[index show], scope: "user_only"},
  "CompensatoryLeaveCredit" => {actions: %w[index show new], scope: "user_only"}
}
employee_permissions = employee_access.each_with_object({}) do |(model, access), permissions|
  ct_model = Catalyst::Model.find_by(name: model)
  next if ct_model.blank?

  actions = ct_model.available_actions.map(&:name) - %w[create update]
  permissions[model] = actions.index_with do |action|
    if access[:actions].include?(action)
      {"is_checked" => "1", "scope_name" => access[:scope]}
    else
      {}
    end
  end
end
employee_role.update_permissions(employee_permissions)

User.find_or_create_by!(email: "test@commutatus.com", first_name: "Test", last_name: "User", ct_role:)

puts "<------------------- Creating Constants -------------------->"
filepath = "#{Rails.root}/imports/constant.csv"
CSV.foreach(filepath, headers: true) do |row|
  parent = Constant.find_by(name: row["parent_name"])
  if row["name"].present?
    constant = Constant.find_or_create_by(name: row["name"], constant_type: row["constant_type"])
    constant.update(parent: parent, short_code: row["short_code"])
  end
end

puts "<------------------- Creating Demo Users -------------------->"
demo_users = [
  {email: "alice@example.com", first_name: "Alice", last_name: "Anderson"},
  {email: "bob@example.com", first_name: "Bob", last_name: "Brown"},
  {email: "carol@example.com", first_name: "Carol", last_name: "Clark"}
]
demo_users.each do |attrs|
  User.create!(ct_role:, **attrs) unless User.exists?(email: attrs[:email])
end

puts "<------------------- Creating Demo Forms -------------------->"
users = User.order(:id).to_a
usd = Constant.find_by(constant_type: :currency, short_code: "USD")
eur = Constant.find_by(constant_type: :currency, short_code: "EUR")
tag_ids = Constant.where(constant_type: :tag).order(:id).limit(5).pluck(:id)
category_ids = Constant.where(constant_type: :category).order(:id).limit(5).pluck(:id)

# Covers every index filter (search, status, user_id, email, age, created_at,
# updated_at) plus the flags and associations used by show/edit display_if
# rules, custom actions and bulk actions.
demo_forms_data = [
  {
    name: "Alpha Onboarding Form", status: :draft, age: 22, email: "alpha@example.com",
    user: users[0], is_active: true, is_featured: true, price: 19.99, currency: usd,
    tag_ids: tag_ids.first(2), category_ids: category_ids.first(1),
    birth_date: 30.years.ago.to_date, last_login_at: 2.hours.ago,
    description: "Draft form for onboarding new users.", preference: "option_1",
    form_url: "https://example.com/forms/alpha", phone: "+1 234 567 8901",
    theme_color: "#4ecdc4", renewal_date: 6.months.from_now.to_date,
    created_at: 2.days.ago, updated_at: 1.day.ago
  },
  {
    name: "Beta Survey Form", status: :published, age: 45, email: "BETA@EXAMPLE.ORG",
    user: users[1], is_active: true, is_featured: false, price: 49.50, currency: eur,
    tag_ids: tag_ids[2, 2] || [], category_ids: category_ids[1, 2] || [],
    birth_date: 40.years.ago.to_date, last_login_at: 1.day.ago,
    description: "Published survey form. Mixed-case email exercises case-insensitive string filtering.",
    preference: "option_2", form_url: "https://example.com/forms/beta", phone: "+44 20 7946 0958",
    theme_color: "#ff6b6b", renewal_date: 1.year.from_now.to_date,
    created_at: 1.month.ago, updated_at: 5.days.ago
  },
  {
    name: "Gamma Feedback Form", status: :rejected, age: 65, email: "gamma@example.com",
    user: users[2], is_active: true, is_featured: false, price: 5.00, currency: usd,
    tag_ids: tag_ids.last(1), category_ids: category_ids.last(2),
    birth_date: 55.years.ago.to_date, last_login_at: 3.days.ago,
    description: "Rejected feedback form.", preference: "option_3",
    form_url: "https://example.com/forms/gamma", phone: "+91 98765 43210",
    theme_color: "#1a535c", created_at: 6.months.ago, updated_at: 1.month.ago
  },
  {
    name: "Delta Wildcard Form", status: :published, age: 30, email: "delta_100%@example.com",
    user: users[0], is_active: false, is_featured: true,
    description: "Email contains _ and % so string filter wildcards can be tested as literals.",
    created_at: 3.months.ago, updated_at: 2.months.ago
  },
  {
    name: "Epsilon No Email", status: :archived, age: 55, email: nil,
    user: users[1], is_active: false, is_featured: false,
    description: "Archived form without an email \u2014 matched by is_empty / is_not string conditions.",
    created_at: 1.year.ago, updated_at: 8.months.ago
  },
  {
    name: "Zeta Empty Email", status: :draft, age: 18, email: "",
    user: users[2], is_active: true, is_featured: false,
    description: "Empty-string email \u2014 also matched by the string is_empty condition.",
    created_at: 1.day.ago, updated_at: 3.hours.ago
  },
  {
    name: "Eta Renewal Form", status: :published, age: 70, email: "eta@example.com",
    user: users[1], is_active: true, is_featured: false, price: 99.95, currency: eur,
    tag_ids: tag_ids.first(3), category_ids: category_ids.first(2),
    birth_date: 25.years.ago.to_date, renewal_date: 3.months.from_now.to_date,
    description: "High-age record for the upper bound of the age range filter.",
    created_at: 10.days.ago, updated_at: 2.days.ago
  },
  {
    name: "Theta Draft Form", status: :draft, age: 35, email: "theta@example.com",
    user: users[0], is_active: true, is_featured: false,
    created_at: 4.hours.ago, updated_at: 1.hour.ago
  },
  {
    name: "Iota Archive Form", status: :archived, age: 42, email: "iota@example.com",
    user: users[2], is_active: false, is_featured: false,
    created_at: 2.years.ago, updated_at: 1.year.ago
  },
  {
    name: "Kappa Featured Form", status: :rejected, age: 28, email: "kappa@example.com",
    user: users[0], is_active: true, is_featured: true, price: 12.75, currency: usd,
    tag_ids: tag_ids.last(2), category_ids: category_ids.last(1),
    description: "Rejected but featured record \u2014 exercises is_featured display rules.",
    created_at: 15.days.ago, updated_at: 7.days.ago
  }
]

demo_forms_data.each do |attrs|
  timestamps = attrs.extract!(:created_at, :updated_at)
  next if DemoForm.exists?(name: attrs[:name])

  form = DemoForm.create!(attrs)
  form.update_columns(timestamps) if timestamps.present?
end

puts "<------------------- Creating Leave Management Examples -------------------->"
leave_user = User.find_or_create_by!(email: "taylor.morgan@example.com") do |user|
  user.first_name = "Taylor"
  user.last_name = "Morgan"
  user.ct_role = employee_role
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

puts "<------------------- Creating Expense Claim Examples -------------------->"
# One claim in each state, so every transition, the bulk actions and the state filters have something to act on.
claimant = User.find_by!(email: "test@commutatus.com")
expense_claim_steps = {
  "Team lunch" => [],
  "Airport taxi" => [[:submitted]],
  "Conference ticket" => [[:submitted], [:approved]],
  "Hotel minibar" => [[:submitted], [:rejected, {rejection_comment: "Personal expense"}]],
  "Client dinner" => [[:submitted], [:approved], [:scheduled, {on: :payment_state}]]
}
expense_claim_steps.each do |title, steps|
  next if ExpenseClaim.exists?(title:)

  claim = ExpenseClaim.create!(title:, amount: rand(20.0..500.0).round(2), user: claimant)
  steps.each { |state, options| claim.transition_to!(state, **options.to_h) }
end

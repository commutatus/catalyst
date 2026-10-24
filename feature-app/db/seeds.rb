# This file should contain all the record creation needed to seed the database with its default values.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Examples:
#
#   movies = Movie.create([{ name: "Star Wars" }, { name: "Lord of the Rings" }])
#   Character.create(name: "Luke", movie: movies.first)

cm_role = CmRole.find_or_create_by!(name: 'Admin')
models = %w[User CmRole Constant DemoForm].freeze
models.each do |model|
  cm_model = CmAdmin::Model.find_by(name: model)
  next if cm_model.blank?

  available_actions = cm_model.available_actions.map(&:name)
  available_actions.each do |action|
    cm_role.cm_permissions.create(action_name: action, ar_model_name: model, scope_name: 'all')
  end
end

User.find_or_create_by!(email: 'test@commutatus.com', first_name: 'Test', last_name: 'User', cm_role:)

puts '<------------------- Creating Users -------------------->'
# Contributors listed in cm_admin.gemspec, plus the wider team
users = [
  { first_name: 'Michael', last_name: 'Victor', email: 'mkv@commutatus.com' },
  { first_name: 'Anbazhagan', last_name: nil, email: 'anbu@commutatus.com' },
  { first_name: 'Barath', last_name: nil, email: 'barath@commutatus.com' },
  { first_name: 'Pranav', last_name: nil, email: 'pranav@commutatus.com' },
  { first_name: 'Mahaveer', last_name: 'Soni', email: 'mahaveer@commutatus.com' },
  { first_name: 'Austin', last_name: 'Jacob', email: 'austin@commutatus.com' },
  { first_name: 'Kishore', last_name: 'Girivasan', email: 'kishore@commutatus.com' },
  { first_name: 'Venkatesh', last_name: 'Pothem', email: 'pothem@commutatus.com' },
  { first_name: 'Brijesh', last_name: 'Sajeev', email: 'brijesh@commutatus.com' },
  { first_name: 'Rian', last_name: 'William Muthu', email: 'rian@commutatus.com' },
  { first_name: 'Nischal', last_name: 'Sharma', email: 'nischal@commutatus.com' }
].freeze
users.each do |attributes|
  User.find_or_create_by!(email: attributes[:email]) do |user|
    user.first_name = attributes[:first_name]
    user.last_name = attributes[:last_name]
    user.cm_role = cm_role
  end
end

puts '<------------------- Creating Constants -------------------->'
filepath = "#{Rails.root}/imports/constant.csv"
CSV.foreach(filepath, headers: true) do |row|
  parent = Constant.find_by(name: row['parent_name'])
  if row['name'].present?
    constant = Constant.find_or_create_by(name: row['name'], constant_type: row['constant_type'])
    constant.update(parent: parent, short_code: row['short_code'])
  end
end

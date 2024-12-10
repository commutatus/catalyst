# This file should contain all the record creation needed to seed the database with its default values.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).
#
# Examples:
#
#   movies = Movie.create([{ name: "Star Wars" }, { name: "Lord of the Rings" }])
#   Character.create(name: "Luke", movie: movies.first)

cm_role = CmRole.find_or_create_by!(name: 'Admin')
models = %w[User CmRole].freeze
models.each do |model|
  cm_model = CmAdmin::Model.find_by(name: model)
  next if cm_model.blank?

  available_actions = cm_model.available_actions.map(&:name)
  available_actions.each do |action|
    cm_role.cm_permissions.create(action_name: action, ar_model_name: model, scope_name: 'all')
  end
end

User.find_or_create_by!(email: 'test@commutatus.com', first_name: 'Test', last_name: 'User', cm_role:)

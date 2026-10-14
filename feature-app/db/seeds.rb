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

puts '<------------------- Creating Constants -------------------->'
filepath = "#{Rails.root}/imports/constant.csv"
CSV.foreach(filepath, headers: true) do |row|
  parent = Constant.find_by(name: row['parent_name'])
  if row['name'].present?
    constant = Constant.find_or_create_by(name: row['name'], constant_type: row['constant_type'])
    constant.update(parent: parent, short_code: row['short_code'])
  end
end

# <------------------- Demo data (non-production) -------------------->
unless Rails.env.production?
  require 'faker'

  def ensure_role_permissions(role, models)
    models.each do |model|
      cm_model = CmAdmin::Model.find_by(name: model)
      next if cm_model.blank?

      existing = role.cm_permissions.where(ar_model_name: model).pluck(:action_name).to_set
      cm_model.available_actions.map(&:name).each do |action|
        role.cm_permissions.create(action_name: action, ar_model_name: model, scope_name: 'all') unless existing.include?(action)
      end
    end
  end

  models = %w[User CmRole Constant DemoForm].freeze
  super_admin_role = CmRole.find_or_create_by!(name: 'Super-Admin')
  ensure_role_permissions(super_admin_role, models)
  admin_role = CmRole.find_or_create_by!(name: 'Admin')
  ensure_role_permissions(admin_role, models)

  puts '<------------------- Creating demo users -------------------->'
  # Ensure the developer account always exists with full access
  austin = User.find_or_initialize_by(email: 'austin@commutatus.com')
  austin.update!(first_name: 'Austin', last_name: 'Commutatus', cm_role: super_admin_role)
  puts "  austin@commutatus.com -> #{austin.cm_role.name}"

  first_names = %w[Olivia Liam Emma Noah Ava Ethan Sophia Lucas Mia Mason Amelia James]
  last_names = %w[Smith Johnson Williams Brown Jones Garcia Miller Davis Rodriguez Martinez]
  15.times do
    User.find_or_create_by!(email: Faker::Internet.unique.email) do |user|
      user.first_name = first_names.sample
      user.last_name = last_names.sample
      user.cm_role = [admin_role, super_admin_role].sample
    end
  rescue ActiveRecord::RecordInvalid
    next
  end

  puts '<------------------- Creating demo forms -------------------->'
  statuses = %w[draft published rejected archived]
  constants = { currency: Constant.currency.pluck(:id), tag: Constant.tag.pluck(:id), category: Constant.category.pluck(:id) }
  40.times do
    user = User.order('RANDOM()').first
    DemoForm.create!(
      name: Faker::Commerce.product_name,
      age: rand(18..90),
      price: rand(10.0..5_000.0).round(2),
      description: Faker::Lorem.paragraph(sentence_count: 3),
      is_active: [true, false].sample,
      is_featured: [true, false].sample,
      birth_date: Faker::Date.birthday(min_age: 18, max_age: 90),
      last_login_at: Faker::Time.between(from: 90.days.ago, to: Time.now),
      form_url: "https://#{Faker::Internet.domain_name}/form/#{SecureRandom.hex(4)}",
      email: Faker::Internet.unique.email,
      phone: Faker::PhoneNumber.phone_number,
      theme_color: Faker::Color.hex_color,
      preference: %w[sms email push none].sample,
      status: statuses.sample,
      position: rand(0..100),
      renewal_date: Faker::Date.between(from: 30.days.ago, to: 365.days.from_now),
      currency_id: constants[:currency].sample,
      tag_ids: constants[:tag].sample(rand(0..3)),
      category_ids: constants[:category].sample(rand(0..2)),
      user_id: user.id
    )
  end

  puts '<------------------- Creating demo API tokens -------------------->'
  20.times do
    user = User.order('RANDOM()').first
    ApiToken.create!(
      user: user,
      token: SecureRandom.hex(32),
      token_type: %w[access refresh pat].sample,
      status: %w[live expired].sample,
      expires_at: Faker::Time.between(from: 1.day.ago, to: 365.days.from_now)
    )
  end

  puts 'Demo seed data created.'
end

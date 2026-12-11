# Seeds for PR review apps only (RAILS_ENV=review, see config/environments/review.rb).
# Runs the shared seeds, then creates the users below. They sign in with an OTP emailed to them,
# so use real addresses. Safe to re-run: existing users are left as they are.
load Rails.root.join("db/seeds.rb")

# Created by db/seeds.rb; its local variables aren't visible here.
ct_role = Catalyst::Role.find_by!(name: "Admin")
# Reviewers use this role, and the chat widget only shows for roles with Catalyst AI on.
ct_role.update!(is_catalyst_ai_enabled: true)

puts "<------------------- Creating Users -------------------->"
# Contributors listed in better-platforms-catalyst.gemspec, plus the wider team
users = [
  {first_name: "Michael", last_name: "Victor", email: "mkv@commutatus.com"},
  {first_name: "Anbazhagan", last_name: nil, email: "anbu@commutatus.com"},
  {first_name: "Barath", last_name: nil, email: "barath@commutatus.com"},
  {first_name: "Pranav", last_name: nil, email: "pranav@commutatus.com"},
  {first_name: "Mahaveer", last_name: "Soni", email: "mahaveer@commutatus.com"},
  {first_name: "Austin", last_name: "Jacob", email: "austin@commutatus.com"},
  {first_name: "Kishore", last_name: "Girivasan", email: "kishore@commutatus.com"},
  {first_name: "Venkatesh", last_name: "Pothem", email: "pothem@commutatus.com"},
  {first_name: "Brijesh", last_name: "Sajeev", email: "brijesh@commutatus.com"},
  {first_name: "Rian", last_name: "William Muthu", email: "rian@commutatus.com"},
  {first_name: "Nischal", last_name: "Sharma", email: "nischal@commutatus.com"}
].freeze
users.each do |attributes|
  User.find_or_create_by!(email: attributes[:email]) do |user|
    user.first_name = attributes[:first_name]
    user.last_name = attributes[:last_name]
    user.ct_role = ct_role
  end
end

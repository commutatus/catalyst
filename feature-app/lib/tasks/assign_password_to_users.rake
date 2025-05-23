namespace :user do
  desc 'Assign random password to all users'
  task assign_password: :environment do
    User.find_each do |user|
      user.save!
    end
  end
end

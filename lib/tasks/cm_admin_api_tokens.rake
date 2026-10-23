namespace :cm_admin do
  desc "Mark API tokens whose expiry date has passed as expired"
  task expire_api_tokens: :environment do
    expired_count = ApiToken.expire_overdue!
    puts "#{expired_count} API token(s) marked as expired."
  end
end

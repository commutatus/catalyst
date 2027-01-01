require "i18n/backend/active_record"

Translation = I18n::Backend::ActiveRecord::Translation

# db:create, db:prepare and db:setup boot the app before the database exists, and assets:precompile often runs without one.
translations_table_exists = begin
  Translation.table_exists?
rescue ActiveRecord::NoDatabaseError
  false
rescue ActiveRecord::ConnectionNotEstablished
  raise unless Catalyst::Engine.rake_task_excluded?

  false
end

if translations_table_exists
  I18n.backend = I18n::Backend::ActiveRecord.new

  I18n::Backend::ActiveRecord.include(I18n::Backend::Memoize)
  I18n::Backend::Simple.include(I18n::Backend::Memoize)
  I18n::Backend::Simple.include(I18n::Backend::Pluralization)

  I18n.backend = I18n::Backend::Chain.new(I18n::Backend::Simple.new, I18n.backend)
end

I18n::Backend::ActiveRecord.configure do |config|
  # config.cache_translations = true # defaults to false
  # config.cleanup_with_destroy = true # defaults to false
  # config.scope = "app_scope" # defaults to nil, won't be used
end

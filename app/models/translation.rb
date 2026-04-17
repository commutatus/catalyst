class Translation < I18n::Backend::ActiveRecord::Translation
  include CmAdmin::Translation

  validates :key, :locale, :value, presence: true
  validates :key, uniqueness: { scope: :locale }
end

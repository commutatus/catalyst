class Catalyst::Translation < I18n::Backend::ActiveRecord::Translation
  include Catalyst::Admin::Translation

  validates :key, :locale, :value, presence: true
  validates :key, uniqueness: {scope: :locale}
end

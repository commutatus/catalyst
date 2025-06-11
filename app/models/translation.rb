class Translation < ApplicationRecord
  include CmAdmin::Translation

  validates :key, presence: true, uniqueness: { scope: :locale }
  validates :value, presence: true
  validates :locale, presence: true

  after_commit :load_translations

  enum :locale, {
    en: 0,
    ar: 1
  }

  def self.to_h
    all.each_with_object({}) do |record, hash|
      hash[record.locale] ||= {}
      keys = record.key.split(".")
      last_key = keys.pop
      nested_hash = keys.inject(hash[record.locale]) { |h, k| h[k] ||= {} }
      nested_hash[last_key] = record.value
    end
  end

  def load_translations
    StaticTranslationStore.load!
  end
end

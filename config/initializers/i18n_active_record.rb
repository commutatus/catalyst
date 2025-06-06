module StaticTranslationStore
  class << self
    attr_reader :translations

    def load!
      @translations = ::Translation.to_h
    end

    def get(locale, key)
      keys = key.to_s.split(".")
      keys.reduce(@translations[locale.to_s]) { |result, k| result.try(:[], k) }
    end
  end
end

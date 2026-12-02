module Catalyst
  module TranslationHelper
    def available_locales(_record = nil, _field_name = nil)
      ::I18n.available_locales.map { |locale| [locale, locale] }
    end
  end
end

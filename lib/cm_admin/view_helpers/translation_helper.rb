module CmAdmin
  module ViewHelpers
    module TranslationHelper
      # Host apps may still have overrides, or editable database translations, under the pre-rename
      # cm_admin scope, so they win over the default.
      def catalyst_t(key, default: nil, **)
        I18n.t("catalyst.#{key}", default: [:"cm_admin.#{key}", default].compact, **)
      end
    end
  end
end

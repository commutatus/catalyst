module Catalyst
  module ViewHelpers
    module TranslationHelper
      # Host apps' editable database translations are stored under the pre-rename cm_admin keys, and
      # the upgrade does not rewrite them, so they still win over the default.
      def catalyst_t(key, default: nil, **)
        I18n.t("catalyst.#{key}", default: [:"cm_admin.#{key}", default].compact, **)
      end
    end
  end
end

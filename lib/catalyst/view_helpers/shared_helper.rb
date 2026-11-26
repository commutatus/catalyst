module Catalyst
  module ViewHelpers
    module SharedHelper
      def associated_record_from_params
        associated_class = params["associated_class"]
        associated_id = params["associated_id"]
        return unless associated_class.is_a?(String) && associated_id.is_a?(String)

        Catalyst::Model.find_by(name: associated_class.classify)&.ar_model&.find_by(id: associated_id)
      end

      def select_options_for_timezones(_ = nil, _ = nil)
        ActiveSupport::TimeZone.all.map(&:tzinfo).map do |tz|
          [tz.identifier, tz.identifier]
        end.uniq.sort
      end

      BOOTSTRAP5_MODAL_CLASSES = {
        "modal-sm" => "dialog-sm", "modal-lg" => "dialog-lg", "modal-xl" => "dialog-xl",
        "modal-fullscreen" => "dialog-fullscreen", "modal-dialog-scrollable" => "dialog-scrollable",
        "modal-dialog-centered" => nil
      }.freeze

      # Bootstrap 6 replaced Modal with Dialog. `modal_configuration[:html_attrs]` used to be applied to
      # `.modal-dialog`, so map any Bootstrap 5 modal classes passed there to their Dialog equivalents.
      def dialog_html_attrs(html_attrs)
        attrs = (html_attrs || {}).to_h.symbolize_keys
        return attrs if attrs[:class].blank?

        classes = Array(attrs[:class]).join(" ").split.map { |name| BOOTSTRAP5_MODAL_CLASSES.fetch(name, name) }
        attrs.merge(class: classes.compact.join(" "))
      end
    end
  end
end

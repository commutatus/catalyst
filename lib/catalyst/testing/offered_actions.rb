require "nokogiri"

module Catalyst
  module Testing
    # Reads which of a record's actions the rendered pages offer: permission, policy scope and display_if combined.
    class OfferedActions
      def initialize(ct_model, record, bodies)
        @ct_model = ct_model
        @record_id = Paths.record_id(record)
        @documents = bodies.map { |body| Nokogiri::HTML5(body.to_s.gsub(%r{</?template>}, "")) }
      end

      def self.checkable!(ct_model, action)
        # A form page's generated <name>_update action shares the page's path but is never shown.
        member_custom = action.action_type.to_s == "custom" && Paths.member?(action) && action.display_type.to_s != "route"
        return if member_custom || %w[edit destroy].include?(action.name)

        raise ArgumentError, "offer_action covers edit, destroy and member custom actions; " \
          "#{ct_model.name} action :#{action.name} is none of those"
      end

      def offered?(action)
        @documents.any? { |document| modal_trigger?(document, action) || link_or_button?(document, action) }
      end

      def names
        @ct_model.available_actions.select { |action| checkable?(action) && offered?(action) }.map(&:name)
      end

      private

      def checkable?(action)
        self.class.checkable!(@ct_model, action)
        true
      rescue ArgumentError
        false
      end

      def modal_trigger?(document, action)
        modal_id = (action.name == "destroy") ? "DestroyModal-#{@record_id}" : "##{action.name.classify}Modal-#{@record_id}"
        document.at_css("[data-fetch-modal-action-name-value='#{action.name}'][data-fetch-modal-record-id-value='#{@record_id}']") ||
          document.at_css("[data-bs-toggle='dialog'][data-bs-target$='#{modal_id}']")
      end

      # Buttons on a show page post to a path relative to it, so paths are compared by their ending.
      def link_or_button?(document, action)
        return false if action.name == "destroy"

        suffix = action.path.to_s.sub(":id", @record_id)
        targets = document.css("form.button_to").map { |form| form["action"] } + document.css("a[href]").map { |link| link["href"] }
        targets.any? { |target| target.to_s.split("?").first.to_s.match?(%r{(\A|/)#{Regexp.escape(suffix)}\z}) }
      end
    end
  end
end

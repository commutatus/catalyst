require "catalyst/testing/listing"
require "catalyst/testing/form_fields"

module Catalyst
  module Testing
    # What a record's show page, or one of its tabs, displays.
    class ShowPage
      include Listing

      # An association without a catalyst block of its own still has a name to report.
      UnregisteredModel = Struct.new(:name, :available_fields)

      attr_reader :ct_model, :record, :response

      def initialize(ct_model, record, response, tab_action: nil)
        @ct_model = ct_model
        @record = record
        @response = response
        @tab_action = tab_action
      end

      def action_name = @tab_action&.name || "show"

      # The rows of an association tab belong to the associated model.
      def listed_model
        return ct_model unless @tab_action&.child_records

        klass = ct_model.ar_model.reflect_on_association(@tab_action.child_records)&.klass
        Catalyst::Model.find_by(name: klass&.name) || UnregisteredModel.new(klass&.name || @tab_action.associated_model_name, {})
      end

      def declared_field!(name)
        declared = FormFields.shown_names(ct_model, action_name)
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, Dsl.unknown(ct_model, "#{action_name} field", name, declared)
      end

      def field_names = document.css(".card-info[data-ct-field-name]").map { |field| field["data-ct-field-name"] }.uniq

      def field_text(name) = document.at_css(".card-info[data-ct-field-name='#{name}'] .card-info__description")&.text&.squish

      def declared_column!(name)
        declared = Array(ct_model.available_fields[action_name]).filter_map { |field| field.try(:field_name)&.to_s }
        declared = Array(listed_model.available_fields["index"]).filter_map { |field| field.try(:field_name)&.to_s } if declared.empty?
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, Dsl.unknown(ct_model, "#{action_name} column", name, declared)
      end

      def declared_tab!(name)
        declared = ct_model.available_tabs.map { |tab| tab.action_name.presence || "show" }
        return name.to_s if declared.include?(name.to_s)

        raise ArgumentError, Dsl.unknown(ct_model, "tab", name, declared)
      end

      def tab_names
        paths = document.css("ul.tabs a.nav-link[href], ul.tabs a.menu-item[href]").map { |link| link["href"].split("?").first }
        ct_model.available_tabs.map { |tab| tab.action_name.presence || "show" }.select do |name|
          paths.include?(Paths.action(ct_model, ct_model.find_action(name), record))
        end
      end
    end
  end
end

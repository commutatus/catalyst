require "nokogiri"

module Catalyst
  module Testing
    # Fills in an action's rendered form the way a user would: keeps what is already there, picks the first option of
    # each select and types a sample into each empty field. Reading the page covers dynamic fields too.
    class ActionForm
      TRANSPORT_FIELDS = %w[_method authenticity_token utf8].freeze
      IGNORED_TYPES = %w[submit button image reset].freeze
      SAMPLES = {
        "email" => "person@example.com", "tel" => "9876543210", "phone" => "9876543210", "number" => "1", "color" => "#336699",
        "url" => "https://example.com"
      }.freeze

      # The block receives a remote select's URL and params, and returns its [label, value] pairs.
      def initialize(html, path, &fetch_options)
        @form = Nokogiri::HTML5(html.to_s).css("form").find { |form| URI(form["action"].to_s).path == path }
        @form&.css("template")&.remove
        @fetch_options = fetch_options
      end

      def found? = !@form.nil?

      def params
        fill
        @params
      end

      # The required fields that have no value to offer: a file, or a select without options.
      def unfilled
        fill
        @unfilled
      end

      private

      def fill
        return if @params

        @pairs = []
        @unfilled = []
        controls.group_by { |control| control["name"] }.each { |name, group| fill_control(name, group) }
        @params = Rack::Utils.parse_nested_query(URI.encode_www_form(@pairs)).with_indifferent_access
      end

      def controls
        @form.css("[name]").reject do |control|
          control["name"].blank? || control.name == "button" || control.key?("disabled") ||
            TRANSPORT_FIELDS.include?(control["name"]) || IGNORED_TYPES.include?(control["type"])
        end
      end

      def fill_control(name, group)
        control = group.last
        case control["type"]
        when "file" then required?(control) && @unfilled << name
        when "radio", "checkbox" then fill_choice(name, group)
        else
          add(name, select_box(control) ? select_values(name, group) : [text_value(control)])
        end
      end

      def add(name, values) = values.each { |value| @pairs << [name, value] }

      # Rails puts a hidden field in front of a check box, holding the value of an unticked one.
      def fill_choice(name, group)
        hidden, choices = group.partition { |control| control["type"] == "hidden" }
        ticked = choices.select { |choice| choice.key?("checked") }
        ticked = [choices.first] if ticked.empty? && (hidden.empty? || name.end_with?("[]"))
        add(name, ticked.any? ? ticked.map { |choice| choice["value"] || "on" } : hidden.map { |control| control["value"] })
      end

      def select_box(control) = control.ancestors(".ct-combobox").first || (control if control.name == "select")

      def select_values(name, group)
        chosen = group.flat_map { |control| (control.name == "select") ? values_of(control, "option[selected]") : control["value"] }
        return chosen.compact_blank if chosen.any?(&:present?)

        box = select_box(group.last)
        value = values_of(box, "option, .menu-item").first || remote_value(box)
        @unfilled << name if value.nil? && required?(box)
        [value.to_s]
      end

      def values_of(element, selector) = element.css(selector).map { |option| option["value"] }.compact_blank

      def remote_value(box)
        toggle = box.at_css("[data-select-fetch-url-value]")
        return if toggle.nil? || @fetch_options.nil?

        dependent = JSON.parse(toggle["data-select-dependent-fields-value"].presence || "{}")
        params = dependent.transform_values { |field| @pairs.assoc(field)&.last }
        @fetch_options.call(toggle["data-select-fetch-url-value"], params).first&.last
      end

      def text_value(control)
        current = (control.name == "textarea") ? control.text.strip : control["value"]
        return current if current.present?

        picker = control.ancestors("[data-datepicker-mode-value]").first
        return date_value(picker["data-datepicker-mode-value"]) if picker
        return "" if control["type"] == "hidden"

        SAMPLES[control["type"]] || sample_named(control["name"]) || "Sample text"
      end

      # A kind has to start a word of the name: "hotel" is not a "tel".
      def sample_named(name) = SAMPLES.find { |kind, _sample| name.match?(/(?<![a-z])#{kind}/i) }&.last

      def date_value(mode)
        case mode
        when "datetime" then Time.current.strftime("%Y-%m-%d %H:%M")
        when "date_range" then "#{Date.current} to #{Date.current + 1}"
        else Date.current.to_s
        end
      end

      def required?(element)
        [element, *element.css("*")].any? { |node| node["data-ct-required"] == "true" || node.key?("required") }
      end
    end
  end
end

module Catalyst
  class BotPresentation
    BADGE_TOKEN = /\[\[badge:([a-z0-9_]+):([a-z0-9_.]+):([^\[\]]+?)\]\]/i
    DATETIME_TOKEN = /\[\[datetime:([a-z0-9_]+):([a-z0-9_]+):([0-9T:.+Z-]+)\]\]/
    ALLOWED_TAGS = %w[p br strong b em i u del ul ol li code pre a blockquote hr
      h1 h2 h3 h4 h5 h6 table thead tbody tr th td span time].freeze

    def self.allowed_attributes
      ActionView::Base.sanitized_allowed_attributes + %w[target]
    end

    class << self
      def time_zone
        user = ::Current.user
        name = user.try(:time_zone).presence || user.try(:timezone).presence
        ActiveSupport::TimeZone[name] if name
      end

      def zone
        time_zone || Time.zone || ActiveSupport::TimeZone["UTC"]
      end

      def tool_result(value, model, fields = nil, prefix = nil)
        fields ||= display_fields(model)
        case value
        when Array then value.map { |item| tool_result(item, model, fields, prefix) }
        when Hash
          tables = nil
          result = value.map do |key, item|
            rendered = if prefix.nil? && key.to_s == "nested_fields" && item.is_a?(Hash)
              rendered_nested, tables = render_nested_fields(item, model)
              rendered_nested
            else
              tool_result(item, model, fields, prefix)
            end
            [key, rendered]
          end.to_h
          result["nested_tables"] = tables if tables&.any?
          display = value.each_with_object({}) do |(key, item), acc|
            next if key.to_s == "nested_fields"

            field = fields.find { |candidate| Catalyst::Mcp::ToolSchema.field_key(candidate).to_s == key.to_s }
            type = field&.field_type || model.ar_model.type_for_attribute(key.to_s).type
            next if item.nil? || item.is_a?(Hash) || item.is_a?(Array)

            acc[key] = if field&.field_type == :badge
              "[[badge:#{model.mcp_name}:#{[prefix, key].compact.join(".")}:#{item}]]"
            elsif type == :datetime
              time = zone.parse(item.to_s)
              time_zone ? time.strftime(datetime_format(field)) : "[[datetime:#{model.mcp_name}:#{key}:#{time.iso8601}]]"
            elsif type == :date
              Date.parse(item.to_s).strftime(field&.format || Catalyst.config.display_date_format)
            elsif model.ar_model.defined_enums.key?(key.to_s) || type == :enum
              item.to_s.titleize
            end
          end.compact
          result["display_values"] = display if display.any?
          result
        else value
        end
      end

      def render_tokens(fragment)
        fragment.xpath(".//text()").each do |node|
          next if node.ancestors.any? { |ancestor| %w[code pre].include?(ancestor.name) }
          next unless node.text.match?(BADGE_TOKEN) || node.text.match?(DATETIME_TOKEN)

          html = ERB::Util.html_escape(node.text).gsub(BADGE_TOKEN) do
            model_name, key, value = Regexp.last_match.captures
            model = Catalyst::Mcp::Registry.mcp_models.find { |item| item.mcp_name == model_name }
            field = badge_field(model, key)
            next ERB::Util.html_escape(value.titleize) unless field

            badge_class = field.badge_class[value.to_sym] || field.badge_class.stringify_keys[value.to_s]
            badge_html = Catalyst::CtBotConversationsController.render(Catalyst::UI::Badge::Component.new(
              label: value.titleize.upcase, badge_class: badge_class.to_s,
              helper_text: field.badge_helper_texts[value.to_sym].to_s
            ), layout: false)
            badge = Nokogiri::HTML.fragment(badge_html).at_css(".status-tag")
            badge.to_html
          end
          html = html.gsub(DATETIME_TOKEN) { datetime_html(*Regexp.last_match.captures) }
          node.replace(Nokogiri::HTML.fragment(html))
        end
      end

      private

      def display_fields(model)
        %i[index show].flat_map { |action| Array(Catalyst::Mcp::ToolSchema.action_fields(model, action)) }
      end

      def badge_field(model, key)
        return unless model

        nested_name, field_name = key.to_s.split(".", 2)
        if field_name
          nested = nested_field_objects(model).find { |item| item.field_name.to_s == nested_name }
          nested&.fields&.find { |item| item.field_name.to_s == field_name && item.field_type == :badge }
        else
          display_fields(model).find { |item| item.field_name.to_s == key.to_s && item.field_type == :badge }
        end
      end

      def nested_field_objects(model)
        Array(model.available_fields[:show]).flat_map do |entity|
          entity.is_a?(Catalyst::Models::Section) ? section_nested_fields(entity) : []
        end
      end

      def section_nested_fields(section)
        section.section_fields.each_with_object([]) do |item, acc|
          case item[:type]
          when :nested_field then acc << item[:object]
          when :nested_section then acc.concat(section_nested_fields(item[:object]))
          end
        end
      end

      def render_nested_fields(nested_fields, model)
        nested_map = nested_field_objects(model).index_by { |candidate| candidate.field_name.to_s }
        rendered = {}
        tables = {}
        nested_fields.each do |name, rows|
          nested = nested_map[name.to_s]
          next rendered[name] = rows unless nested

          rendered_rows = tool_result(rows, model, nested.fields, name.to_s)
          rendered[name] = rendered_rows
          tables[name] = nested_table(nested, rendered_rows) if rendered_rows.is_a?(Array)
        end
        [rendered, tables]
      end

      def nested_table(nested, rows)
        columns = nested.fields.map do |field|
          [Catalyst::Mcp::ToolSchema.field_key(field).to_s, field.label.presence || field.field_name.to_s.humanize]
        end
        lines = ["| #{columns.map(&:last).join(" | ")} |", "|#{Array.new(columns.size, "---").join("|")}|"]
        rows.each do |row|
          cells = columns.map { |key, _| table_cell(row.dig("display_values", key) || row[key]) }
          cells[0] = "[#{cells[0]}](#{row["record_url"]})" if row["record_url"].present? && cells[0] != "—"
          lines << "| #{cells.join(" | ")} |"
        end
        lines.join("\n")
      end

      def table_cell(value)
        case value
        when nil then "—"
        when true, false then value ? "Yes" : "No"
        when Hash, Array then "—"
        else value.to_s.gsub("|", "\\|").gsub(/\r\n?|\n/, "<br>")
        end
      end

      def datetime_html(model_name, key, value)
        model = Catalyst::Mcp::Registry.mcp_models.find { |item| item.mcp_name == model_name }
        field = model && display_fields(model).find { |item| item.field_name.to_s == key }
        Catalyst::CtBotConversationsController.helpers.local_time(Time.iso8601(value), datetime_format(field))
      rescue ArgumentError
        "Unavailable date"
      end

      def datetime_format(field)
        format = (field&.format || Catalyst.config.display_datetime_format).gsub(/%[-_0]?[Hk]/, "%I")
        return format if format.match?(/%[pP]/)

        format.match?(/%[-_0]?[Il]/) ? "#{format} %p" : "#{format} %I:%M %p"
      end
    end
  end
end

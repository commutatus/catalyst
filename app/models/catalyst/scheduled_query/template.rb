# frozen_string_literal: true

# Fills {{steps.N.path}} placeholders with earlier step results, e.g. {{steps.1.data.0.email}}.
class Catalyst::ScheduledQuery::Template
  PLACEHOLDER = /\{\{\s*steps\.(\d+)((?:\.[\w-]+)*)\s*\}\}/
  LABEL_KEYS = %w[name title full_name email display_name].freeze
  # Keeps a long list from flooding the email.
  MAX_LINES = 50

  def initialize(results)
    @results = results
  end

  # html_keys (send_email's body) are sent as HTML, so their values are escaped.
  def render(arguments, html_keys: [])
    (arguments || {}).to_h { |key, value| [key, render_value(value, html: html_keys.include?(key))] }
  end

  private

  attr_reader :results

  def render_value(value, html:)
    case value
    when String then render_string(value, html:)
    when Hash then value.transform_values { |nested| render_value(nested, html: false) }
    when Array then value.map { |nested| render_value(nested, html: false) }
    else value
    end
  end

  def render_string(text, html:)
    text.gsub(PLACEHOLDER) do
      lines = Array(format_value(lookup(Regexp.last_match(1).to_i, Regexp.last_match(2)))).map(&:to_s)
      html ? lines.map { |line| ERB::Util.html_escape(line) }.join("<br>") : lines.join("\n")
    end
  end

  def lookup(number, path)
    unless number.between?(1, results.size)
      raise Catalyst::Error, "{{steps.#{number}#{path}}} refers to a step that has not run yet"
    end

    path.delete_prefix(".").split(".").reduce(results[number - 1]) do |node, key|
      case node
      when Hash then node[key]
      when Array then node[key.to_i] if key.match?(/\A\d+\z/)
      end
    end
  end

  def format_value(value)
    return [label(value)] unless value.is_a?(Array)

    lines = value.first(MAX_LINES).map { |item| label(item) }
    lines << "…and #{value.size - MAX_LINES} more" if value.size > MAX_LINES
    lines
  end

  def label(value)
    return value.to_s unless value.is_a?(Hash)

    value.values_at(*LABEL_KEYS).compact_blank.first&.to_s || "##{value["id"]}"
  end
end

# frozen_string_literal: true

module RuboCop
  module Cop
    module Catalyst
      # Checks that hand-written section titles, page titles, display names,
      # labels and headers are in Title Case, with known acronyms in capitals.
      # Short words (`of`, `in`, `the`, ...) stay lowercase unless they are the
      # first or last word. Interpolated strings, symbols and I18n keys are skipped.
      #
      # @example
      #   # bad
      #   section "Location details" do
      #     field :api_token, label: "Api token"
      #   end
      #
      #   # good
      #   section "Location Details" do
      #     field :api_token, label: "API Token"
      #   end
      #
      # @example Acronyms: [DRE]
      #   # bad
      #   page_title "Dre locations"
      #
      #   # good
      #   page_title "DRE Locations"
      class TitleCase < Base
        include Helpers
        extend AutoCorrector

        MSG = "Use Title Case for the %<kind>s: `%<expected>s`."
        POSITIONAL_TITLES = {
          section: "section title",
          show_section: "section title",
          nested_form_section: "section title",
          page_title: "page title",
          display_name: "display name"
        }.freeze
        OPTION_TITLES = {page_title: "page title", display_name: "display name", label: "label", header: "header"}.freeze
        LABEL_METHODS = %i[column field form_field].freeze
        ACTION_METHODS = %i[index show new edit destroy dashboard custom_action bulk_action importable sort filter].freeze
        RESTRICT_ON_SEND = (POSITIONAL_TITLES.keys + LABEL_METHODS + ACTION_METHODS).uniq.freeze
        I18N_KEY = /\A[\w.]+\.\w+\z/
        QUOTES = %w[" '].freeze

        def on_send(node)
          return unless dsl_call?(node)

          kind = POSITIONAL_TITLES[node.method_name]
          check(node.first_argument, kind) if kind
          option_keys(node).each { |key| check(option_pair(node, key)&.value, OPTION_TITLES[key]) }
        end

        private

        def option_keys(node)
          LABEL_METHODS.include?(node.method_name) ? %i[label header] : %i[page_title display_name]
        end

        def check(node, kind)
          return unless node&.str_type?

          title = node.value
          return if title.match?(I18N_KEY)

          expected = ::Catalyst::TitleCase.titleize(title, acronyms: Array(cop_config["Acronyms"]))
          return if expected == title

          add_offense(node, message: format(MSG, kind:, expected:)) do |corrector|
            quote = node.loc.begin&.source
            next unless QUOTES.include?(quote) && !node.source.include?("\\")

            corrector.replace(node, "#{quote}#{expected}#{quote}")
          end
        end
      end
    end
  end
end

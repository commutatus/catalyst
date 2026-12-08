module Catalyst
  module HotwireNative
    # Tab bars can't draw Font Awesome icons, so this picks the nearest native one for a sidebar icon:
    # an SF Symbols name on iOS, a Material Symbols name on Android.
    module TabIcon
      DEFAULT = {ios: "square.grid.2x2", android: "apps"}.freeze
      MORE = {ios: "ellipsis", android: "more_horiz"}.freeze

      # Keyed by the Font Awesome icon name without its `fa-` prefix.
      SYMBOLS = {
        %w[user circle-user user-tie] => {ios: "person", android: "person"},
        %w[users user-group people-group] => {ios: "person.2", android: "group"},
        %w[house home] => {ios: "house", android: "home"},
        %w[calendar calendar-days calendar-day calendar-plus calendar-check calendar-alt] => {ios: "calendar", android: "event"},
        %w[file file-lines file-alt file-invoice file-user clipboard clipboard-list] => {ios: "doc.text", android: "description"},
        %w[newspaper blog book pen-to-square] => {ios: "newspaper", android: "article"},
        %w[chart-line chart-bar chart-pie chart-simple gauge tachometer-alt] => {ios: "chart.bar", android: "dashboard"},
        %w[paper-plane] => {ios: "paperplane", android: "send"},
        %w[briefcase] => {ios: "briefcase", android: "work"},
        %w[tag tags] => {ios: "tag", android: "sell"},
        %w[envelope] => {ios: "envelope", android: "mail"},
        %w[gear gears cog cogs] => {ios: "gearshape", android: "settings"}
      }.flat_map { |names, symbols| names.map { |name| [name, symbols] } }.to_h.freeze

      def self.for(font_awesome_classes, platform)
        symbols = Catalyst.config.hotwire_native_icons.to_h.stringify_keys.reverse_merge(SYMBOLS)
        name = font_awesome_classes.to_s.split.map { |css_class| css_class.delete_prefix("fa-") }.find { |css_class| symbols.key?(css_class) }

        symbols.fetch(name, DEFAULT).with_indifferent_access[platform] || DEFAULT.fetch(platform.to_sym)
      end
    end
  end
end

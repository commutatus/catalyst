# frozen_string_literal: true

require "json"
require "yaml"

module Catalyst
  module MobileSync
    # Draws a tab bar image for each sidebar Font Awesome icon, from the Font Awesome Free package the engine installs
    # with npm. Pro-only icons get none: the apps then show the native symbol the path configuration also sends.
    class TabIcons
      DIR = File.expand_path("../../../node_modules/@fortawesome/fontawesome-free", __dir__)
      PACKAGE_JSON = File.expand_path("../../../package.json", __dir__)
      FREE_STYLES = %w[solid regular brands].freeze
      THIN_STYLES = %w[light thin].freeze
      ANDROID_DIR = "android/app/src/main/res/drawable"
      IOS_DIR = "ios/Catalyst/Assets.xcassets/TabIcons"
      IOS_POINTS = 25
      ANDROID_DP = 24
      # Font Awesome glyphs fill their box, while native tab icons keep a margin around the glyph.
      BOX_SCALE = 1.2

      def self.version
        JSON.parse(File.read(PACKAGE_JSON)).dig("dependencies", "@fortawesome/fontawesome-free")
      end

      attr_reader :icons, :dir

      def initialize(css_classes, dir: DIR)
        @icons = css_classes.filter_map { |classes| HotwireNative::FontAwesomeIcon.parse(classes) }.uniq.sort_by(&:image_name)
        @dir = dir.to_s
      end

      # { "android/app/src/main/res/drawable/fa_solid_house.xml" => [content, file mode], ... }
      def files
        return {} if icons.empty?
        raise Error, "Font Awesome Free is not installed in #{dir}. Run `npm install` in #{File.expand_path("../../..", dir)}." unless File.directory?(dir)

        icons.each_with_object({}) do |icon, files|
          svg = svg_for(icon)
          files.merge!(drawings(icon.image_name, svg)) if svg
        end
      end

      private

      def svg_for(icon)
        name = canonical_name(icon.name)
        fallbacks = THIN_STYLES.include?(icon.style) ? %w[regular solid brands] : %w[solid regular brands]
        ([shim_style(icon.name), icon.style] + fallbacks).compact.intersection(FREE_STYLES).each do |style|
          path = File.join(dir, "svgs", style, "#{name}.svg")
          return File.read(path) if File.file?(path)
        end
        nil
      end

      # Sidebars still use Font Awesome 4 and 5 names (`fa-th-large`), which the web kit's shims draw too.
      def canonical_name(name)
        return name if FREE_STYLES.any? { |style| File.file?(File.join(dir, "svgs", style, "#{name}.svg")) }

        aliases.fetch(name) { shims.dig(name, "name") || name }
      end

      # Font Awesome 4's outlined names (`fa-clock-o`) are shimmed to the regular style.
      def shim_style(name)
        HotwireNative::FontAwesomeIcon::STYLES[shims.dig(name, "prefix")]
      end

      def aliases
        @aliases ||= YAML.load_file(File.join(dir, "metadata/icons.yml")).each_with_object({}) do |(name, icon), aliases|
          icon.dig("aliases", "names").to_a.each { |old_name| aliases[old_name] = name }
        end
      end

      def shims
        @shims ||= YAML.load_file(File.join(dir, "metadata/shims.yml"))
      end

      def drawings(image_name, svg)
        min_x, min_y, width, height = svg[/viewBox="([^"]+)"/, 1].split.map(&:to_f)
        side = [width, height].max * BOX_SCALE
        box = {x: min_x + (width - side) / 2, y: min_y + (height - side) / 2, side:}
        paths = svg.scan(/<path d="([^"]+)"/).flatten
        license = svg[/<!--!(.*?)-->/m, 1].to_s.strip.gsub("--", "-")

        {
          "#{ANDROID_DIR}/#{image_name}.xml" => [android_vector(box, paths, license), 0o644],
          "#{IOS_DIR}/#{image_name}.imageset/#{image_name}.svg" => [ios_svg(box, paths, license), 0o644],
          "#{IOS_DIR}/#{image_name}.imageset/Contents.json" => [ios_contents(image_name), 0o644]
        }
      end

      def android_vector(box, paths, license)
        path_elements = paths.map do |data|
          <<~XML.chomp
            <path
                        android:fillColor="@android:color/black"
                        android:pathData="#{data}" />
          XML
        end
        <<~XML
          <?xml version="1.0" encoding="utf-8"?>
          <!-- #{license} -->
          <vector xmlns:android="http://schemas.android.com/apk/res/android"
              android:width="#{ANDROID_DP}dp"
              android:height="#{ANDROID_DP}dp"
              android:viewportWidth="#{number(box[:side])}"
              android:viewportHeight="#{number(box[:side])}">
              <group
                  android:translateX="#{number(-box[:x])}"
                  android:translateY="#{number(-box[:y])}">
                  #{path_elements.join("\n            ")}
              </group>
          </vector>
        XML
      end

      def ios_svg(box, paths, license)
        side = number(box[:side])
        %(<svg xmlns="http://www.w3.org/2000/svg" width="#{IOS_POINTS}" height="#{IOS_POINTS}" viewBox="0 0 #{side} #{side}">) +
          "<!--! #{license} -->" +
          %(<g transform="translate(#{number(-box[:x])} #{number(-box[:y])})">#{paths.map { |data| %(<path d="#{data}"/>) }.join}</g></svg>\n)
      end

      def ios_contents(image_name)
        JSON.generate(
          images: [{filename: "#{image_name}.svg", idiom: "universal"}],
          info: {author: "xcode", version: 1},
          properties: {"preserves-vector-representation": true, "template-rendering-intent": "template"}
        )
      end

      def number(value)
        rounded = value.round(2)
        (rounded % 1).zero? ? rounded.to_i.to_s : rounded.to_s
      end
    end
  end
end

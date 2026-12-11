module Catalyst
  module HotwireNative
    # A sidebar entry's Font Awesome icon, named like the tab bar image `rails catalyst:mobile:sync` draws for it.
    class FontAwesomeIcon < Data.define(:style, :name)
      STYLES = {
        "fa" => "solid", "fas" => "solid", "fa-solid" => "solid",
        "far" => "regular", "fa-regular" => "regular",
        "fab" => "brands", "fa-brands" => "brands",
        "fal" => "light", "fa-light" => "light",
        "fat" => "thin", "fa-thin" => "thin",
        "fad" => "duotone", "fa-duotone" => "duotone"
      }.freeze
      MODIFIER = /\Afa-(sharp(-duotone)?|fw|width-auto|2?xs|sm|lg|2?xl|\d+x|spin(-pulse|-reverse)?|pulse|beat(-fade)?|fade|bounce|shake|flip(-\w+)?|rotate-\w+|border|pull-\w+|inverse|stack(-\dx)?|li|ul|swap-opacity)\z/
      NAME = /\Afa-[a-z0-9]+(-[a-z0-9]+)*\z/

      def self.parse(css_classes)
        classes = css_classes.to_s.split
        name = classes.find { |css_class| NAME.match?(css_class) && !STYLES.key?(css_class) && !MODIFIER.match?(css_class) }
        return unless name

        new(style: classes.filter_map { |css_class| STYLES[css_class] }.last || "solid", name: name.delete_prefix("fa-"))
      end

      def image_name
        "fa_#{style}_#{name.tr("-", "_")}"
      end
    end
  end
end

module Catalyst
  module Upgrade
    module PropshaftMigration
      class StylesheetRewriter
        URL = /(?<![\w-])url\(\s*(?<quote>["']?)(?<path>[^"'()\s]+)\k<quote>\s*\)/
        EXTERNAL_URL = /\A(?:[a-z]+:|\/\/|#)|[$%<{]/i
        ASSET_KINDS = "(?:asset|image|font|video|audio|stylesheet|javascript)".freeze
        ARGUMENT = /(?:(?<quote>["'])(?<quoted>(?:(?!\k<quote>)[^\n])+)\k<quote>|(?<plain>[\w@.\/-]+\.\w+(?:[?#][\w#&=.-]*)?))/
        URL_HELPER = /(?<![\w$-])#{ASSET_KINDS}[-_]url\(\s*#{ARGUMENT}\s*(?:,\s*["']?\w+["']?\s*)?\)/
        PATH_HELPER = /(?<![\w-])url\(\s*#{ASSET_KINDS}[-_]path\(\s*#{ARGUMENT}\s*\)\s*\)/
        ERB_PATH = /<%=\s*(?:asset|image|font)_(?:path|url)[\s(]\s*(?<quote>["'])(?<path>[^"'#]+)\k<quote>\s*\)?\s*%>/
        ERB_URL = /url\(\s*(?<outer>["']?)#{ERB_PATH}(?<suffix>[?#][^"')\s]*)?\k<outer>\s*\)/
        HEADER_COMMENT = %r{\A\s*/\*.*?\*/[ \t]*\n?}m
        DIRECTIVE = /^[ \t]*(?:\/?\*|\/\/)=[ \t]*(?<name>\w+)(?:[ \t]+(?<argument>[^\s*]+))?[ \t]*(?<close>\*\/)?[ \t]*\n?/
        PHONE_INPUT_IMAGE = %r{\A/?(?:assets/)?intl-tel-input/build/img/((?:flags|globe)(?:@2x)?\.webp)\z}

        def initialize(index:)
          @index = index
        end

        def rewrite(path, content)
          content = rewrite_erb_urls(content) if path.end_with?(".erb")
          content = rewrite_directives(path, content)
          content = content.gsub(PATH_HELPER) { asset_url($~) }.gsub(URL_HELPER) { asset_url($~) }
          directory = @index.stylesheet_directory(path)
          content.gsub(URL) { |original| rewrite_url($~[:path], directory) || original }
        end

        private

        def rewrite_erb_urls(content)
          content.gsub(ERB_URL) { "url(\"#{rooted($~[:path])}#{$~[:suffix]}\")" }
        end

        def asset_url(match) = "url(\"#{rooted(match[:quoted] || match[:plain])}\")"

        def rooted(path) = path.match?(%r{\A(?:/|\w+:|#(?!\{))}) ? path : "/#{path.delete_prefix("./")}"

        # Sprockets looked relative URLs up from the asset root; Propshaft starts at the stylesheet's own folder.
        def rewrite_url(url, directory)
          return if url.match?(EXTERNAL_URL)

          path, suffix = url.match(/\A([^?#]+)(.*)\z/m)&.captures
          return if path.nil?

          image = path[PHONE_INPUT_IMAGE, 1]
          return "url(\"/catalyst/intl-tel-input/#{image}\")" if image

          logical_path = if path.start_with?("#{@index.prefix}/")
            @index.find(path.delete_prefix("#{@index.prefix}/"))
          elsif !path.start_with?("/", ".") && !directory.empty?
            @index.find(path)
          end
          "url(\"/#{logical_path}#{suffix}\")" if logical_path
        end

        # A header is converted as a whole, as moving only some of its files would change the cascade.
        def rewrite_directives(path, content)
          header = content[HEADER_COMMENT]
          return content unless header&.match?(DIRECTIVE)
          return content.sub(header) { header.gsub(/^[ \t]*\*=[ \t]*require_self[ \t]*\n/, "") } unless path.end_with?(".css")

          directives = header.to_enum(:scan, DIRECTIVE).map { $~ }
          own_rules, files = directives.partition { |directive| directive[:name] == "require_self" }
          imports = files.map { |directive| css_import(directive) }
          return content if imports.include?(nil) || (own_rules.any? && files.any? && directives.last[:name] != "require_self")

          comment = header.gsub(DIRECTIVE) { $~[:close] ? " */\n" : "" }
          comment = "" if comment.match?(%r{\A\s*/?[\s*]*\*/\s*\z})
          comment + imports.join + content.delete_prefix(header)
        end

        def css_import(directive)
          return unless directive[:name] == "require" && directive[:argument]

          name = directive[:argument].delete("\"'").delete_prefix("./").delete_suffix(".css")
          logical_path = @index.find("#{name}.css")
          "@import url(\"/#{logical_path}\");\n" if logical_path
        end
      end
    end
  end
end

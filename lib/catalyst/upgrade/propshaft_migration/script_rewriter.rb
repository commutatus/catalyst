module Catalyst
  module Upgrade
    module PropshaftMigration
      class ScriptRewriter
        SERVED = %r{\A(?:app/javascript|(?:app|lib|vendor)/assets)/}
        ERB_PATH = /(?<outer>["'`])#{StylesheetRewriter::ERB_PATH}\k<outer>/

        def initialize(index:)
          @index = index
          # `="` is an HTML attribute inside a string, where a call can't go.
          @hardcoded = %r{(?<![=\\(])(?<call>\(\s*)?(?<quote>["'`])#{Regexp.escape(index.prefix)}/(?<path>[\w@./-]+\.#{AssetIndex::EXTENSION_PATTERN})(?<suffix>[?#][\w=&.#-]*)?\k<quote>}i
        end

        def rewrite(path, content)
          return content unless path.match?(SERVED)

          content = content.gsub(ERB_PATH) { "RAILS_ASSET_URL(\"/#{$~[:path].delete_prefix("/")}\")" } if path.end_with?(".erb")
          content = content.gsub(/\bDEFAULT_PREVIEW_IMAGE_SRC\b/, "DEFAULT_PREVIEW_SRC") if content.include?("upload_preview_helpers")
          content.gsub(@hardcoded) do |original|
            match = $~
            logical_path = @index.find(match[:path])
            next original if logical_path.nil? || (match[:call] && match.pre_match.match?(/\burl\z/))

            "#{match[:call]}RAILS_ASSET_URL(\"/#{logical_path}#{match[:suffix]}\")"
          end
        end
      end
    end
  end
end

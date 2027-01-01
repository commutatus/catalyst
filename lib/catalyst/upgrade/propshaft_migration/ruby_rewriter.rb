require "prism"

module Catalyst
  module Upgrade
    module PropshaftMigration
      class RubyRewriter
        SPROCKETS_GEMS = /\A(?:sprockets(?:[-_].+)?|sassc-rails|sass-rails|dartsass-sprockets)\z/
        SPROCKETS_REQUIRES = %r{\A(?:sprockets(?:[-/].+)?|sassc-rails|sass-rails|dartsass-sprockets)\z}
        DROPPED_SETTINGS = %w[
          allow_digest_in_js cache_limit cache_store check_precompiled_asset compile compress css_compressor debug digest
          enabled export_concurrent gzip initialize_on_precompile js_compressor precompile raise_runtime_errors resolve_assets_in_css_urls
          resolve_with unknown_asset_fallback
        ].freeze
        DROPPED_SETTING_COMMENT = /\A\s*#\s*(?:Rails\.application\.)?config\.assets\.(?:#{DROPPED_SETTINGS.join("|")})\b/
        # Comments that Rails generates above the lines that are removed.
        GENERATED_COMMENT = /
          \A\s*\#\s*(?:
            .*\bsprockets\b | Use\ (?:SCSS|Sass)\b | Compress\ (?:CSS|JavaScripts?)\b |
            Do\ not\ fall\ ?back\ to\ assets\ pipeline | Precompile\ additional\ assets |
            application\.js,\ application\.css | folder\ are\ already\ added |
            Debug\ mode\ disables\ concatenation | This\ option\ may\ cause\ significant\ delays |
            number\ of\ complex\ assets | Generate\ digests\ for\ assets | Asset\ digests\ allow |
            Checks\ for\ improperly\ declared | Raises\ helpful\ error\ messages
          )
        /xi
        HELPERS = %w[
          image_tag image_path image_url asset_path asset_url path_to_image url_to_image path_to_asset url_to_asset
          stylesheet_link_tag stylesheet_path stylesheet_url javascript_include_tag javascript_path javascript_url
          favicon_link_tag preload_link_tag video_tag video_path video_url audio_tag audio_path audio_url font_path font_url
          image_submit_tag
        ].freeze

        def initialize(index:)
          @index = index
          @hardcoded = %r{\A#{Regexp.escape(index.prefix)}/([\w@./-]+\.#{AssetIndex::EXTENSION_PATTERN})((?:[?#].*)?)\z}i
        end

        def rewrite(path, content)
          result = Prism.parse(content)
          return content unless result.success?

          collector = Collector.new
          result.value.accept(collector)
          edits = removals(content, result, collector.statements)
          edits += string_edits(path, collector) unless path.start_with?("spec/", "test/")
          apply(content, edits)
        end

        private

        Statement = Struct.new(:node, :call)
        Text = Struct.new(:node, :helper_argument, :scope)

        class Collector < Prism::Visitor
          attr_reader :statements, :texts

          def initialize
            @statements = []
            @texts = []
            @helper_arguments = Set.new.compare_by_identity
            @scopes = []
            super
          end

          def visit_statements_node(node)
            node.body.each { |statement| @statements << Statement.new(statement, unwrap_modifier(statement)) }
            super
          end

          def visit_if_node(node)
            modifier?(node) ? visit_modifier(node) : super
          end

          def visit_unless_node(node)
            modifier?(node) ? visit_modifier(node) : super
          end

          def visit_call_node(node)
            if HELPERS.include?(node.name.to_s)
              node.arguments&.arguments.to_a.each { |argument| collect_values(argument) }
            end
            super
          end

          def visit_def_node(node)
            @scopes.push(node.receiver ? :singleton : :instance)
            super
            @scopes.pop
          end

          def visit_singleton_class_node(node)
            outer, @scopes = @scopes, []
            @singleton_class = true
            super
            @singleton_class = false
            @scopes = outer
          end

          def visit_string_node(node)
            scope = (@singleton_class && @scopes.any?) ? :singleton : @scopes.last
            @texts << Text.new(node, @helper_arguments.include?(node), scope)
          end

          private

          # `gem "x" if y` is removed as a whole, so its body isn't a statement of its own.
          def visit_modifier(node)
            node.predicate.accept(self)
            node.statements.body.each { |statement| statement.accept(self) }
          end

          def modifier?(node)
            node.end_keyword_loc.nil? && node.statements && node.statements.location.start_offset < node.predicate.location.start_offset
          end

          def unwrap_modifier(node)
            conditional = node.is_a?(Prism::IfNode) || node.is_a?(Prism::UnlessNode)
            (conditional && modifier?(node)) ? node.statements.body.first : node
          end

          def collect_values(node)
            case node
            when Prism::StringNode then @helper_arguments << node
            when Prism::OrNode then [node.left, node.right].each { |side| collect_values(side) }
            when Prism::ParenthesesNode then collect_values(node.body) if node.body
            when Prism::StatementsNode then collect_values(node.body.last)
            when Prism::ElseNode then collect_values(node.statements) if node.statements
            when Prism::IfNode
              [node.statements, node.subsequent].compact.each { |branch| collect_values(branch) }
            end
          end
        end

        def removals(content, result, statements)
          lines = content.lines
          removed = statements.select { |statement| sprockets_statement?(statement.call) }
            .filter_map { |statement| whole_lines(lines, statement.node.location) }.flat_map(&:to_a)
          removed += result.comments.filter_map do |comment|
            line = comment.location.start_line
            line if lines[line - 1].match?(DROPPED_SETTING_COMMENT)
          end
          removed = removed.to_set
          removed.to_a.sort.each do |line|
            line -= 1
            while line.positive? && !removed.include?(line) && lines[line - 1].match?(GENERATED_COMMENT)
              removed << line
              line -= 1
            end
          end
          line_edits(lines, removed)
        end

        # Also removes the blank lines that would be left doubled, or at the start or end of a block.
        def line_edits(lines, removed)
          kept = ->(index) { index.between?(0, lines.length - 1) && !removed.include?(index + 1) }
          blank = ->(index) { lines[index].strip.empty? }
          removed.to_a.sort.each do |line|
            above = (line - 2).downto(0).find(&kept)
            below = (line...lines.length).find(&kept)
            if below && blank[below] && (above.nil? || blank[above] || lines[above].match?(/\b(?:do|then)(?:\s*\|[^|]*\|)?\s*\z/))
              removed << (below + 1)
            elsif above && blank[above] && (below.nil? || lines[below].match?(/\A\s*end\b/))
              removed << (above + 1)
            end
          end

          offset = 0
          ranges = lines.map { |line| offset...(offset += line.bytesize) }
          removed.map { |line| [ranges[line - 1], ""] }
        end

        def whole_lines(lines, location)
          before = lines[location.start_line - 1].byteslice(0, location.start_column)
          after = lines[location.end_line - 1].byteslice(location.end_column..)
          location.start_line..location.end_line if before.strip.empty? && after.match?(/\A\s*(?:#.*)?\s*\z/)
        end

        def sprockets_statement?(node)
          return dropped_setting?(node.name.to_s.delete_suffix("="), node.receiver) if node.is_a?(Prism::CallNode) && node.attribute_write?
          return dropped_setting?(node.read_name, node.receiver) if node.is_a?(Prism::CallOperatorWriteNode) || node.is_a?(Prism::CallOrWriteNode)
          return false unless node.is_a?(Prism::CallNode)

          argument = node.arguments&.arguments&.first
          case node.name
          when :gem then node.receiver.nil? && argument.is_a?(Prism::StringNode) && argument.unescaped.match?(SPROCKETS_GEMS)
          when :require then node.receiver.nil? && argument.is_a?(Prism::StringNode) && argument.unescaped.match?(SPROCKETS_REQUIRES)
          when :<<, :push, :concat, :append
            list = node.receiver
            list.is_a?(Prism::CallNode) && dropped_setting?(list.name, list.receiver)
          else false
          end
        end

        def dropped_setting?(name, receiver)
          DROPPED_SETTINGS.include?(name.to_s) && receiver.is_a?(Prism::CallNode) && receiver.name == :assets &&
            receiver.receiver.is_a?(Prism::CallNode) && receiver.receiver.name == :config
        end

        def string_edits(path, collector)
          collector.texts.filter_map do |text|
            node = text.node
            quote = node.opening_loc&.slice
            next unless ['"', "'"].include?(quote) && node.closing_loc&.slice == quote
            # Escapes such as "\xFF" can make a string invalid in a valid file.
            next unless node.unescaped.valid_encoding?

            match = node.unescaped.match(@hardcoded)
            logical_path = match && @index.find(match[1])
            next if logical_path.nil?

            replacement = replacement(path, text, "#{quote}#{logical_path}#{match[2]}#{quote}")
            [node.location.start_offset...node.location.end_offset, replacement] if replacement
          end
        end

        def replacement(path, text, name)
          return name if text.helper_argument || path == "config/importmap.rb"
          return if path.start_with?("config/", "db/")
          return "asset_path(#{name})" if path.end_with?(".jbuilder")
          return if text.scope.nil?
          return "asset_path(#{name})" if text.scope == :instance && path.start_with?("app/helpers/", "app/components/")

          "ActionController::Base.helpers.asset_path(#{name})"
        end

        def apply(content, edits)
          bytes = content.b
          edits.sort_by { |range, _| -range.begin }.each { |range, replacement| bytes[range] = replacement.b }
          bytes.force_encoding(content.encoding)
        end
      end
    end
  end
end

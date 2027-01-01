module Catalyst
  module Upgrade
    module PropshaftMigration
      class TemplateRewriter
        # `= image_tag ...`, `- logo = ...` and `p.logo= image_tag ...`
        CODE_LINE = /\A\s*(?:[-=]|[\w.#:-]+={1,2}[<>]?\s)/
        TEXT_BLOCK = /\A(\s*)(?:[|'<]|(?!ruby:)\w+:\s*$|:\w+)/
        COMMENT = %r{\A(\s*)(?:/(?!!)|-#)}
        RUBY_BLOCK = /\A(\s*)(?:ruby:\s*$|:ruby\b)/

        def initialize(index:)
          @index = index
          path = "#{Regexp.escape(index.prefix)}/(?<path>[\\w@./-]+\\.#{AssetIndex::EXTENSION_PATTERN})(?<suffix>[?#][\\w=&.#-]*)?"
          helpers = RubyRewriter::HELPERS.join("|")
          @helper_argument = %r{(?<before>\b(?:#{helpers})(?:\s*\(\s*|[ \t]+))(?<quote>["'])#{path}\k<quote>}i
          @quoted = %r{(?<!\\)(?<quote>["'])#{path}\k<quote>}i
          @bare = %r{(?<=["'\s(=,]|&quot;)#{path}(?![\w/-])}i
        end

        def rewrite(path, content)
          case File.extname(path)
          when ".erb" then rewrite_erb(content)
          when ".slim" then rewrite_indented(content) { |line| slim_line(line) }
          when ".haml" then rewrite_indented(content) { |line| haml_line(line) }
          end
        end

        private

        def rewrite_erb(content)
          content.split(/(<%.*?%>)/m).map do |part|
            if part.start_with?("<%#", "<%%") then part
            elsif part.start_with?("<%") then ruby_code(part)
            else substitute(part, @bare) { |_match, name| "<%= asset_path(\"#{name}\") %>" }
            end
          end.join
        end

        # Yields the lines that are markup or code, and handles text, embedded-language and comment blocks itself.
        def rewrite_indented(content)
          block_indent = nil
          block_type = nil
          content.lines.map do |line|
            indent = line[/\A[ \t]*/].length
            block_indent = nil if block_indent && !line.strip.empty? && indent <= block_indent
            unless block_indent
              block_type = {comment: COMMENT, ruby: RUBY_BLOCK, text: TEXT_BLOCK}.find { |_type, pattern| line.match?(pattern) }&.first
              block_indent = indent if block_type
            end

            case block_indent && block_type
            when :comment then line
            when :ruby then ruby_code(line)
            when :text then interpolate(line)
            else yield line
            end
          end.join
        end

        def slim_line(line)
          return ruby_code(line) if line.match?(CODE_LINE)
          return interpolate(line) if line.match?(/<\w/)

          line = helper_arguments(line)
          line = substitute(line, @quoted) do |match, name|
            next if nested?(match)

            match.pre_match.match?(/[\w-]={1,2}\z/) ? "asset_path(\"#{name}\")" : "\"\#{asset_path(\"#{name}\")}\""
          end
          interpolate(line)
        end

        def haml_line(line)
          return ruby_code(line) if line.match?(/\A\s*(?:[-=]|[%.#][\w.#:-]*=\s)/)

          line = helper_arguments(line)
          substitute(line, @quoted) { |match, name| "asset_path(\"#{name}\")" if match.pre_match.match?(/\{.*(?:=>|:)\s*\z/) }
        end

        def ruby_code(code)
          quoted = helper_arguments(code)
          substitute(quoted, @quoted) { |match, name| "asset_path(#{match[:quote]}#{name}#{match[:quote]})" unless nested?(match) }
        end

        # Whether the string is part of a longer one, such as "url('/assets/a.png')".
        def nested?(match)
          other_quote = (match[:quote] == "'") ? '"' : "'"
          match.pre_match[/[^\n]*\z/].count(other_quote).odd?
        end

        def helper_arguments(code)
          substitute(code, @helper_argument) { |match, name| "#{match[:before]}#{match[:quote]}#{name}#{match[:quote]}" }
        end

        def interpolate(line) = substitute(line, @bare) { |_match, name| "\#{asset_path(\"#{name}\")}" }

        def substitute(text, pattern)
          text.gsub(pattern) do |original|
            match = Regexp.last_match
            logical_path = @index.find(match[:path])
            (logical_path && yield(match, "#{logical_path}#{match[:suffix]}")) || original
          end
        end
      end
    end
  end
end

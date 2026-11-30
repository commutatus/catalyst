require "prism"

module Catalyst
  module Upgrade
    class Rewriter
      RUBY_EXTENSIONS = %w[.rb .rake .jbuilder].freeze
      TEMPLATE_EXTENSIONS = %w[.slim .erb .haml].freeze
      ASSET_EXTENSIONS = %w[.js .css .scss].freeze
      LOCALE_EXTENSIONS = %w[.yml .yaml].freeze
      ASSOCIATION = /^([ \t]*)(belongs_to|has_one|has_many|has_and_belongs_to_many)([ \t]+):(\w+)([^\n]*)$/
      MOUNT_PATH_PLACEHOLDER = "CATALYST_ENGINE_MOUNT_PATH"
      TRANSLATION_SCOPE_PLACEHOLDER = "CATALYST_TRANSLATION_STORAGE_SCOPE"

      # host_concerns: constant paths of the host's admin concerns, such as ["CmAdmin::BlogPost"].
      def initialize(host_concerns: [])
        @concern_names = host_concerns.to_h { |name| [name, name.sub(/\ACmAdmin::/, "Catalyst::Admin::")] }
      end

      def rewrite(path, content, admin_concern: false)
        extension = File.extname(path)
        ruby = RUBY_EXTENSIONS.include?(extension)

        content = rewrite_concern_header(content) if admin_concern
        if ruby
          content = rewrite_plain_constants(content)
          content = rewrite_associations(content)
          content = content.gsub(/\b(class_name|class|from):(\s*)(["'])(::)?(#{Names::PLAIN_NAMES.join("|")})\3/) do
            "#{$1}:#{$2}#{$3}#{Names::MODELS.fetch($5)}#{$3}"
          end
        end
        content = rewrite_dsl(content) if ruby && content.match?(dsl_block_pattern)
        if TEMPLATE_EXTENSIONS.include?(extension)
          # Templates aren't parsed, so plain names only change in forms that can only be code.
          content = content.gsub(/(?<![\w:])(::)?(#{Names::PLAIN_NAMES.join("|")})(?=\.[a-z_]|::[A-Z])/) do
            "#{$1}#{Names::MODELS.fetch($2)}"
          end
        end
        if ruby || TEMPLATE_EXTENSIONS.include?(extension)
          content = rewrite_constants(content)
          content = rewrite_api_controller_targets(content)
          content = content.gsub(/\blayout(\s*\(?\s*)(["'])cm_admin\2/) { "layout#{$1}#{$2}catalyst#{$2}" }
        end
        content = rewrite_paths(content) if ruby || TEMPLATE_EXTENSIONS.include?(extension) || ASSET_EXTENSIONS.include?(extension)
        content = rewrite_route_proxy_and_translation_keys(content) if ruby || TEMPLATE_EXTENSIONS.include?(extension)
        content = rewrite_frontend_names(content) if TEMPLATE_EXTENSIONS.include?(extension) || ASSET_EXTENSIONS.include?(extension)
        content = rewrite_auth_registrations(content) if ruby
        content = rewrite_devise_module(content) if ruby
        content = rewrite_renamed_methods(content) if ruby
        content = content.gsub(/^(\s*)cm_admin:(?=\s*(#.*)?$)/, '\1catalyst:') if LOCALE_EXTENSIONS.include?(extension)
        content = rewrite_table_references(qualify_top_level_constants(rewrite_factories(content))) if ruby
        content = content.gsub(/(["'])#{Regexp.escape(Names::ACTION_NOTIFICATION.first)}\1/) { "#{$1}#{Names::ACTION_NOTIFICATION.last}#{$1}" } if ruby
        content = rewrite_testing_names(content) if ruby && spec?(path)
        rewrite_legacy_prefixes(content)
      end

      # Associations to an engine model whose options continue on the next line, which rewrite leaves
      # alone: [line number, association name, class name].
      def multiline_associations(content)
        lines = content.lines
        lines.each_with_index.filter_map do |line, index|
          match = line.match(ASSOCIATION)
          next unless match && match[5].rstrip.end_with?(",", "\\")

          model = %w[belongs_to has_one].include?(match[2]) ? match[4].camelize : match[4].singularize.camelize
          target = Names::MODELS[model]
          next if target.nil? || lines[index + 1, 4].to_a.join.include?("class_name:")

          [index + 1, match[4], target]
        end
      end

      # Strings that are exactly an old engine table name ("cm_roles"), which could be a table or a
      # route key, so they are left for a person: [line number, table name].
      def bare_table_names(content)
        result = Prism.parse(content)
        return [] unless result.success?

        string_nodes(result.value).filter_map do |node|
          [node.location.start_line, node.unescaped] if Names::TABLES.key?(node.unescaped)
        end
      end

      # Names such as OtpRequest that the file also defines inside another module (Auth::OtpRequest).
      # A bare reference to them there is ambiguous, so it is left alone for a person to check.
      def ambiguous_plain_constants(content)
        result = Prism.parse(content)
        return [] unless result.success?

        nested_definitions = Set.new
        collect_plain_constants(result.value, [], nested_definitions, nested: false)
        nested_definitions.to_a
      end

      private

      # module CmAdmin            module Catalyst
      #   module BlogPost   =>      module Admin::BlogPost
      # keeps Catalyst in the lexical scope and needs no re-indenting, so heredocs are untouched.
      def rewrite_concern_header(content)
        content = content.sub(/^module CmAdmin\n((?:[ \t]*(?:#.*)?\n)*)  (module|class) /) do
          "module Catalyst\n#{$1}  #{$2} Admin::"
        end
        content.sub(/^(module|class) CmAdmin::/, '\1 Catalyst::Admin::')
      end

      def rewrite_constants(content)
        content = rewrite_api_module_headers(content)
        @concern_names.merge(Names::ENGINE_CONCERNS).sort_by { |old_name, _| -old_name.length }.each do |old_name, new_name|
          content = content.gsub(/(?<![\w:])(::)?#{Regexp.escape(old_name)}(?!\w)/) { "#{$1}#{new_name}" }
        end
        Names.constants.merge(Names::API_CONSTANTS).sort_by { |old_name, _| -old_name.length }.each do |old_name, new_name|
          content = content.gsub(/(?<![\w:])(::)?#{old_name}(?!\w)/) { "#{$1}#{new_name}" }
        end
        content = content.gsub(/(?<![\w:])(::)?Catalyst::Api::(?:Cm|Ct)(?=[A-Z])/) { "#{$1}Catalyst::Api::" }
        content.gsub(/(?<![\w:])(::)?CmAdmin(?!\w)/) { "#{$1}Catalyst" }
      end

      def rewrite_api_module_headers(content)
        content.gsub(/^([ \t]*)module (?:Cm|Ct)Api\n([ \t]*)(module|class) (?:Cm|Ct)(?=[A-Z])/) do
          "#{$1}module Catalyst::Api\n#{$2}#{$3} "
        end
      end

      def rewrite_api_controller_targets(content)
        content = content.gsub(%r{(["'])(/?)(?:cm|ct)_api/(?:cm|ct)_support_tickets(?=#[a-z_])}) do
          "#{$1}#{$2}catalyst/api/support_tickets"
        end
        content = content.gsub(%r{(["'])(/?)(?:cm|ct)_api/api_docs(?=#[a-z_])}) do
          "#{$1}#{$2}catalyst/api/api_docs"
        end
        content = content.gsub(%r{(["'])catalyst/api/(?:cm|ct)_support_tickets(?=#[a-z_])}, '\1catalyst/api/support_tickets')
        content.gsub(%r{(["'])api/(?:cm|ct)_support_tickets(?=#[a-z_])}, '\1api/support_tickets')
      end

      def rewrite_plain_constants(content)
        result = Prism.parse(content)
        return content unless result.success?

        references = []
        nested_definitions = Set.new
        collect_plain_constants(result.value, references, nested_definitions, nested: false)
        bytes = content.b
        references.reject { |reference| !reference[:explicit] && nested_definitions.include?(reference[:name]) }
          .map { |reference| reference[:location] }.sort_by(&:start_offset).reverse_each do |location|
            slice = bytes.byteslice(location.start_offset, location.length)
            leading = slice.start_with?("::") ? "::" : ""
            bytes[location.start_offset, location.length] = "#{leading}#{Names.plain_constants.fetch(slice.delete_prefix("::"))}".b
          end
        bytes.force_encoding(content.encoding)
      end

      # In Foo::Translation only Foo is a top-level reference, so a path with a parent is followed into
      # its parent alone. A class or module defined inside another one is not the engine's constant.
      def collect_plain_constants(node, references, nested_definitions, nested:)
        case node
        when Prism::ConstantReadNode
          references << {name: node.name.to_s, location: node.location, explicit: false} if Names.plain_constants.key?(node.name.to_s)
        when Prism::ConstantPathNode
          if node.parent
            collect_plain_constants(node.parent, references, nested_definitions, nested:)
          elsif Names.plain_constants.key?(node.name.to_s)
            references << {name: node.name.to_s, location: node.location, explicit: true}
          end
        when Prism::ClassNode, Prism::ModuleNode
          name = node.constant_path
          if name.is_a?(Prism::ConstantReadNode) && nested
            nested_definitions << name.name.to_s if Names.plain_constants.key?(name.name.to_s)
          else
            collect_plain_constants(name, references, nested_definitions, nested:)
          end
          collect_plain_constants(node.superclass, references, nested_definitions, nested:) if node.is_a?(Prism::ClassNode) && node.superclass
          collect_plain_constants(node.body, references, nested_definitions, nested: true) if node.body
        else
          node.compact_child_nodes.each { |child| collect_plain_constants(child, references, nested_definitions, nested:) }
        end
      end

      # belongs_to :cm_role and has_many :api_tokens name an engine model, and Rails infers the class
      # from that name, which no longer exists. A statement that continues on the next line is left alone.
      def rewrite_associations(content)
        content.gsub(ASSOCIATION) do
          indent, macro, space, name, rest = $1, $2, $3, $4, $5
          code, comment = rest.split(/(?=[ \t]+#(?!\{))/, 2)
          code ||= ""
          model = %w[belongs_to has_one].include?(macro) ? name.camelize : name.singularize.camelize
          target = Names::MODELS[model]
          if target.nil? || code.match?(/\bclass_name:|\bthrough:|,\s*\z|\\\s*\z|\bdo\s*(\|[^|]*\|)?\s*\z|\{\s*\z/)
            next "#{indent}#{macro}#{space}:#{name}#{rest}"
          end

          "#{indent}#{macro}#{space}:#{name}#{code}, class_name: \"#{target}\"#{comment}"
        end
      end

      # factory :cm_role and Fabricator(:cm_role) infer the class from the name, which no longer exists.
      def rewrite_factories(content)
        content = content.gsub(/^([ \t]*factory[ \t]+):(\w+)([^\n]*?)([ \t]+do\b)/) do
          target = Names::MODELS[$2.camelize]
          (target && !$3.include?("class:")) ? "#{$1}:#{$2}#{$3}, class: \"#{target}\"#{$4}" : $&
        end
        content.gsub(/\bFabricator\(\s*:(\w+)\s*\)/) do
          target = Names::MODELS[$1.camelize]
          target ? "Fabricator(:#{$1}, from: \"#{target}\")" : $&
        end
      end

      # Inside `module Catalyst`, a bare Current or Role now finds the engine's Catalyst::Current or
      # Catalyst::Role. Before the rename such a reference could only mean the top-level constant, so it
      # gets a leading ::.
      def qualify_top_level_constants(content)
        result = Prism.parse(content)
        return content unless result.success?

        locations = []
        result.value.statements.body.each do |node|
          next unless node.is_a?(Prism::ModuleNode) && node.constant_path.is_a?(Prism::ConstantReadNode) && node.constant_path.name == :Catalyst

          collect_engine_tail_references(node.body, locations) if node.body
        end
        bytes = content.b
        locations.sort_by(&:start_offset).reverse_each { |location| bytes.insert(location.start_offset, "::") }
        bytes.force_encoding(content.encoding)
      end

      def collect_engine_tail_references(node, locations)
        case node
        when Prism::ConstantReadNode
          locations << node.location if engine_tails.include?(node.name.to_s)
        when Prism::ConstantPathNode
          collect_engine_tail_references(node.parent, locations) if node.parent
        when Prism::ClassNode, Prism::ModuleNode
          collect_engine_tail_references(node.superclass, locations) if node.is_a?(Prism::ClassNode) && node.superclass
          collect_engine_tail_references(node.body, locations) if node.body
        else
          node.compact_child_nodes.each { |child| collect_engine_tail_references(child, locations) }
        end
      end

      def engine_tails
        @engine_tails ||= Names::MODELS.merge(Names::OTHER_CONSTANTS).values.map { |name| name.delete_prefix("Catalyst::") }.to_set << "Admin"
      end

      # The engine's route proxy is named after its namespace. rewrite_legacy_prefixes changes the
      # helper names themselves from cm_* to ct_*. The top-level locale key is renamed to catalyst:,
      # so lookups of its keys follow.
      def rewrite_route_proxy_and_translation_keys(content)
        content = content.gsub(/(?<![\w"'.\/:@$-])cm_admin\.(?=[a-z_]\w*[?!]?)/, "catalyst.")
        content = content.gsub("respond_to?(:cm_admin)", "respond_to?(:catalyst)")
        content.gsub(/\b((?:I18n\.)?(?:t|translate)\b\(?\s*)(["'])cm_admin\./) { "#{$1}#{$2}catalyst." }
      end

      def spec?(path) = path.start_with?("spec/", "test/")

      def rewrite_testing_names(content)
        content = content.gsub(/(?<![\w@$])(#{Names::TESTING_METHODS.join("|")})(?!\w)/) { $1.sub("cm_admin_", "catalyst_") }
        content.gsub(/(["'])(#{Names::TESTING_SHARED_EXAMPLES.keys.map { |name| Regexp.escape(name) }.join("|")})\1/) do
          "#{$1}#{Names::TESTING_SHARED_EXAMPLES.fetch($2)}#{$1}"
        end
      end

      # Engine tables are renamed (cm_roles => ct_roles). In SQL strings ("cm_roles.name",
      # "JOIN cm_roles") and nested where/joins hashes (where(cm_roles: {...})) a table name can only be a
      # table; association names (cm_roles.where) and URLs ("/cm_admin/cm_roles") are left alone.
      def rewrite_table_references(content)
        tables = Names::TABLES.keys.sort_by { |name| -name.length }.join("|")
        content = content.gsub(/(?<![\w:])(#{tables}):(\s*)\{/) { "#{Names::TABLES.fetch($1)}:#{$2}{" }

        result = Prism.parse(content)
        return content unless result.success?

        bytes = content.b
        string_nodes(result.value).sort_by { |node| node.content_loc.start_offset }.reverse_each do |node|
          location = node.content_loc
          text = bytes.byteslice(location.start_offset, location.length).force_encoding(content.encoding)
          rewritten = text.gsub(/(?<![\w\/])(#{tables})(?=\.[a-z_*"`])/) { Names::TABLES.fetch($1) }
          rewritten = rewritten.gsub(/\b(FROM|JOIN|INTO|UPDATE|TABLE)(\s+)(#{tables})\b/i) { "#{$1}#{$2}#{Names::TABLES.fetch($3)}" }
          bytes[location.start_offset, location.length] = rewritten.b if rewritten != text
        end
        bytes.force_encoding(content.encoding)
      end

      def string_nodes(node, found = [])
        found << node if node.is_a?(Prism::StringNode) && node.content_loc
        node.compact_child_nodes.each { |child| string_nodes(child, found) }
        found
      end

      def dsl_block_pattern
        /(?<![\w:.@$"'])cm_admin(?=\s+do\b|\s*\{)/
      end

      def rewrite_dsl(content)
        content = content.gsub(dsl_block_pattern, "catalyst")
        content.gsub(/(?<![\w:.@$"'])(#{Names::DSL_METHODS.join("|")})\b(?![:?!=])/) { $1.delete_prefix("cm_") }
      end

      # "cm_admin/custom", 'cm_admin/main/table' and so on. URLs ("/cm_admin/...") keep their path.
      # Sprockets directives (//= link_tree ../stylesheets/cm_admin) are not quoted, so they get their own rule.
      def rewrite_paths(content)
        content = content.gsub("cm_admin/cm_mcp", "catalyst/mcp")
        content = content.gsub("cm_admin/ct_mcp", "catalyst/mcp")
        content = content.gsub("catalyst/cm_mcp", "catalyst/mcp")
        content = content.gsub("catalyst/ct_mcp", "catalyst/mcp")
        content = content.gsub(%r{(["'`])cm_admin/}, '\1catalyst/')
        content = content.gsub(%r{\b((?:render|partial|template|layout):?[ \t]*\(?[ \t]*(?:partial:[ \t]*)?)(["'])/cm_admin/}, '\1\2/catalyst/')
        content = content.gsub(%r{^(\s*(?://|\*)=\s*\w+\s+.*)$}) { $1.gsub(%r{(?<![\w-])cm_admin(?=/|\s|$)}, "catalyst").sub(%r{catalyst/cm_admin\.css\b}, "catalyst/application.css") }
        content.gsub(%r{(["'])catalyst/cm_admin(\.css)?\1}) { "#{$1}catalyst/application#{$2}#{$1}" }
      end

      def rewrite_frontend_names(content)
        content = content.gsub(/\bcmAdminConfig\b/, "catalystConfig")
        content = content.gsub(/(?<![\w-])Catalyst:view-changed\b/, "catalyst:view-changed")
        content.gsub(/\.cm-admin(?=-static(?![\w-])|(?![\w-]))/, ".catalyst")
      end

      def rewrite_devise_module(content)
        content = content.gsub(/(?<!\w)cm_admin_authenticatable(?!\w)/, "catalyst_authenticatable")
        content.gsub(/(?<!\w)CmAdminAuthenticatable(?!\w)/, "CatalystAuthenticatable")
      end

      # The gem registers its Devise strategy and model itself, so host registrations of them
      # (Devise.add_module, Warden::Strategies.add, autoload, require) are removed as whole
      # statements; the model's own `devise ..., :catalyst_authenticatable` line stays, since
      # the module is what puts the strategy in the scope's warden chain. `include OtpAuthenticatable`
      # also goes: the concern is removed in favour of Catalyst::OtpRequest.generate!/verify?, so a
      # surviving include would raise NameError on boot.
      def rewrite_auth_registrations(content)
        result = Prism.parse(content)
        return content unless result.success?

        locations = []
        collect_auth_removals(result.value, locations)
        return content if locations.empty?

        bytes = content.b
        ranges = locations.sort_by(&:start_offset).map { |location| line_range(bytes, location) }
        merge_adjacent_ranges(bytes, ranges).reverse_each do |range|
          bytes[consume_trailing_blank_lines(bytes, range)] = "".b
        end
        bytes.force_encoding(content.encoding)
      end

      def collect_auth_removals(node, locations)
        if node.is_a?(Prism::CallNode) && auth_removal?(node)
          locations << node.location
          return
        end
        node.compact_child_nodes.each { |child| collect_auth_removals(child, locations) }
      end

      def auth_removal?(node)
        receiver = node.receiver&.location&.slice&.delete_prefix("::")
        first_argument = node.arguments&.arguments&.first
        case node.name
        when :add_module
          receiver == "Devise" && auth_symbol?(first_argument, Names::AUTHENTICATABLE_MODULES)
        when :add
          receiver == "Warden::Strategies" && auth_symbol?(first_argument, Names::AUTHENTICATABLE_MODULES)
        when :autoload
          receiver == "Devise::Models" && auth_symbol?(first_argument, Names::AUTHENTICATABLE_CONSTANTS)
        when :require, :require_relative
          receiver.nil? && first_argument && auth_require?(first_argument)
        when :include
          receiver.nil? && node.arguments&.arguments&.one? && otp_authenticatable_constant?(first_argument)
        else
          false
        end
      end

      def otp_authenticatable_constant?(node)
        (node.is_a?(Prism::ConstantReadNode) && node.name == :OtpAuthenticatable) ||
          (node.is_a?(Prism::ConstantPathNode) && node.parent.nil? && node.name == :OtpAuthenticatable)
      end

      def auth_symbol?(node, names)
        node.is_a?(Prism::SymbolNode) && names.include?(node.unescaped)
      end

      def auth_require?(node)
        node.location.slice.match?(%r{devise/(models|strategies)/(#{Names::AUTHENTICATABLE_MODULES.join("|")})(\.rb)?})
      end

      # The statement's whole lines: the line start when only indent precedes it, a trailing
      # same-line comment, and the final newline.
      def line_range(bytes, location)
        start_offset = location.start_offset
        rewound = start_offset
        rewound -= 1 while rewound.positive? && bytes.getbyte(rewound - 1).chr.match?(/[ \t]/)
        start_offset = rewound if rewound.zero? || bytes.getbyte(rewound - 1) == 10

        end_offset = location.end_offset
        end_offset += 1 while end_offset < bytes.bytesize && [32, 9].include?(bytes.getbyte(end_offset))
        if bytes.getbyte(end_offset) == 35
          end_offset += 1 while end_offset < bytes.bytesize && bytes.getbyte(end_offset) != 10
        end
        end_offset += 1 if end_offset < bytes.bytesize && bytes.getbyte(end_offset) == 10
        start_offset...end_offset
      end

      # Statements separated only by whitespace are removed as one range, so the blank-line
      # handling applies to the group rather than leaving a double blank inside it.
      def merge_adjacent_ranges(bytes, ranges)
        ranges.each_with_object([]) do |range, merged|
          if merged.any? && bytes.byteslice(merged.last.end...range.begin).to_s.match?(/\A\s*\z/)
            merged[-1] = merged.last.begin...range.end
          else
            merged << range
          end
        end
      end

      def consume_trailing_blank_lines(bytes, range)
        return range unless range.begin.zero? || bytes.byteslice(0, range.begin).end_with?("\n\n")

        end_offset = range.end
        loop do
          ahead = end_offset
          ahead += 1 while ahead < bytes.bytesize && [32, 9].include?(bytes.getbyte(ahead))
          break unless ahead < bytes.bytesize && bytes.getbyte(ahead) == 10

          end_offset = ahead + 1
        end
        range.begin...end_offset
      end

      def rewrite_renamed_methods(content)
        content = content.gsub(/\bcm_admin_models\b/, "catalyst_models")
        content = content.gsub(/\bcm_admin_mail\b/, "send_email")
        content = content.gsub(/\bcm_recognize_path\b/, "catalyst_recognize_path")
        content.gsub("deprecators[:cm_admin]", "deprecators[:catalyst]")
      end

      def rewrite_legacy_prefixes(content)
        urls = []
        content = content.gsub(%r{https?://[^\s"'`<>]+}) do |url|
          urls << url
          "CATALYST_UPGRADE_URL_#{urls.length - 1}"
        end
        content = content.gsub(%r{/cm_admin(?=/|[\s"'`?#&:)]|$)}, "/#{MOUNT_PATH_PLACEHOLDER}")
        content = content.gsub("X-CM-Helper-Method", "X-CT-Helper-Method")
        content = content.gsub(/(config\.scope\s*=\s*["'])cm_admin(["'])/, "\\1#{TRANSLATION_SCOPE_PLACEHOLDER}\\2")
        content = content.gsub(/(?<![A-Za-z0-9])cm_admin(?=_|\b)/, "catalyst")
        content = content.gsub(/(?<!\w)cm_index(?!\w)/, "index")
        content = content.gsub(/(?<![A-Za-z0-9])cm_(?=[a-z0-9]|\b)/, "ct_")
        content = content.gsub(/(?<![\w-])cm-admin-static(?!\w)/, "catalyst-static")
        content = content.gsub(/(?<![\w-])cm-admin(?![\w-])/, "catalyst")
        content = content.gsub(/(?<!\w)cm-(?=[a-z0-9])/, "ct-")
        content = content.gsub(/(?<!\w)cmAdminConfig\b/, "catalystConfig")
        content = content.gsub(/cm(?=[A-Z])/, "ct")
        content = content.gsub(/CmAdmin(?=[A-Z]|\b)/, "Catalyst")
        content = content.gsub(/Cm(?=[A-Z])/, "Ct")
        content = content.gsub(/\bCM_AUTH_IDENTIFIER_OPTIONS\b/, "CT_AUTH_IDENTIFIER_OPTIONS")
        content = content.gsub(TRANSLATION_SCOPE_PLACEHOLDER, "cm_admin")
        content = content.gsub("/#{MOUNT_PATH_PLACEHOLDER}", "/cm_admin")
        content.gsub(/CATALYST_UPGRADE_URL_(\d+)/) { urls[$1.to_i] }
      end
    end
  end
end

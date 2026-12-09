module Catalyst
  module UI
    module Flowchart
      # `source` is raw Mermaid (e.g. written by Catalyst AI); `steps` lead into its first node.
      class Component < Catalyst::ApplicationComponent
        # Mermaid's own theme CSS outranks ours (ID selector), so tones are Mermaid classDefs, not SCSS.
        TONES = {
          neutral: "fill:#ffffff,stroke:#d9dee3,color:#3b4352",
          info: "fill:#eef5fe,stroke:#2f80ed,color:#1a4f99",
          success: "fill:#eefaf7,stroke:#30c39e,color:#1d6b56",
          warning: "fill:#fff8e9,stroke:#ffc845,color:#7a5901",
          danger: "fill:#feefef,stroke:#f83636,color:#a11d1d",
          muted: "fill:#f3f4f6,stroke:#c7ced5,color:#6b7586,stroke-dasharray:5 4"
        }.freeze
        SHAPES = {rounded: ["(", ")"], pill: ["([", "])"]}.freeze
        DIRECTIONS = %w[LR TD].freeze
        STEP_KEYS = %i[title subtitle icon tone shape].freeze

        def initialize(steps: [], source: nil, direction: "LR", animated: true,
          error_text: "This flowchart couldn't be drawn.")
          @steps = steps.map { |step| normalize(step) }
          @source = source.presence
          @direction = validate_inclusion!(:direction, direction.to_s, DIRECTIONS)
          @animated = animated
          @error_text = error_text
          raise ArgumentError, "#{self.class.name}: pass steps or source" if @steps.empty? && @source.nil?
        end

        def mermaid
          lines = [header, *@steps.each_with_index.map { |step, i| node("S#{i}", step) }]
          edges = (0...@steps.size - 1).map { |i| ["S#{i}", "S#{i + 1}"] }
          edges << ["S#{@steps.size - 1}", source_entry] if @steps.any? && source_entry
          edges.each_with_index { |(from, to), i| lines << "#{from} e#{i}@--> #{to}" }
          lines.concat(source_body)
          lines.concat(TONES.map { |tone, style| "classDef #{tone} #{style}" })
          @steps.each_with_index { |step, i| lines << "class S#{i} #{step[:tone]}" }
          lines.concat(edges.each_index.map { |i| "e#{i}@{ animate: true }" }) if @animated
          lines.join("\n")
        end

        private

        def normalize(step)
          step = step.to_h.symbolize_keys
          unknown = step.keys - STEP_KEYS
          raise ArgumentError, "#{self.class.name}: unknown step keys #{unknown.inspect}" if unknown.any?
          raise ArgumentError, "#{self.class.name}: every step needs a title" if step[:title].blank?

          step.merge(
            tone: validate_inclusion!(:tone, (step[:tone] || :neutral).to_sym, TONES.keys),
            shape: validate_inclusion!(:shape, (step[:shape] || :rounded).to_sym, SHAPES.keys)
          )
        end

        def header
          "flowchart #{source_lines.first.to_s[/\Aflowchart\s+(\w+)/, 1] || @direction}"
        end

        # Bold lives in the label (not CSS) so Mermaid measures it when sizing the box.
        def node(id, step)
          icon = step[:icon].present? ? "fa:fa-#{step[:icon]} " : ""
          subtitle = Array(step[:subtitle]).map { |line| ERB::Util.html_escape(line) }.join("<br>")
          label = "#{icon}<b>#{ERB::Util.html_escape(step[:title])}</b>"
          label += "<br><small>#{subtitle}</small>" if subtitle.present?
          open, close = SHAPES.fetch(step[:shape])
          "#{id}#{open}\"#{label}\"#{close}"
        end

        def source_lines
          @source_lines ||= @source.to_s.lines.map(&:strip).reject(&:blank?)
        end

        def source_body
          source_lines.reject { |line| line.start_with?("flowchart") }
        end

        def source_entry
          source_body.find { |line| line.include?("-->") }&.slice(/\A\w+/)
        end
      end
    end
  end
end

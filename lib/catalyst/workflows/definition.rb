module Catalyst
  module Workflows
    # A workflow's stored steps: {"target_model" => "BlogPost", "steps" => [{"kind" => "query", ...}, ...]}.
    # Checked when saved and again before every run, so a filter or column later removed from the admin screen stops
    # the workflow with a clear error instead of reading something the screen no longer shows.
    class Definition
      attr_reader :raw

      def initialize(raw)
        @raw = raw.is_a?(Hash) ? raw.deep_stringify_keys : raw
      end

      def valid? = errors.empty?

      def errors
        @errors ||= collect_errors
      end

      def ct_model
        return @ct_model if defined?(@ct_model)

        @ct_model = Catalyst::Model.find_by(name: raw["target_model"].to_s) if raw.is_a?(Hash)
      end

      def steps
        @steps ||= Array(raw["steps"]).each_with_index.map do |config, position|
          config = config.is_a?(Hash) ? config : {}
          Workflows.step_kinds.fetch(config["kind"].to_s).new(config, ct_model, position)
        end
      end

      private

      def collect_errors
        return ["must be a JSON object with target_model and steps"] unless raw.is_a?(Hash)
        return ["is larger than #{MAX_DEFINITION_BYTES / 1.kilobyte} KB"] if raw.to_json.bytesize > MAX_DEFINITION_BYTES

        unknown = raw.keys - %w[target_model steps]
        return ["has unknown keys #{unknown.to_sentence}; allowed: target_model and steps"] if unknown.any?
        return ["target_model #{raw["target_model"].inspect} is not a Catalyst model"] if ct_model.nil?

        structure_errors.presence || steps.flat_map(&:errors)
      end

      def structure_errors
        configs = raw["steps"]
        return ["steps must be a list of 1 to #{MAX_STEPS} steps"] unless configs.is_a?(Array) && configs.size.between?(1, MAX_STEPS)

        kinds = configs.map { |config| config.is_a?(Hash) ? config["kind"].to_s : "" }
        unknown = kinds.reject { |kind| Workflows.step_kinds.key?(kind) }
        return ["unknown step kinds #{unknown.map(&:inspect).to_sentence}; allowed: #{Workflows.step_kinds.keys.to_sentence}"] if unknown.any?
        return ["the first step must be a query"] unless kinds.first == "query"
        return ["needs at least one deliver step"] if kinds.exclude?("deliver")

        []
      end
    end
  end
end

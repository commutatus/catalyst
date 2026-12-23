require "catalyst/testing"
require "catalyst/testing/factory_draft"

module Catalyst
  module Testing
    # Drafts the missing factories of the host app's models, then builds one record of each model and lists the failures.
    # Covers the user model and the models with a catalyst block, or every model with all:, or the ones named in only:.
    class FactorySetup
      def initialize(all: false, only: [], except: [], root: Rails.root, style: Records.style, output: $stdout)
        raise ArgumentError, "Add factory_bot_rails or fabrication to the test group of your Gemfile first" if style.nil?

        @all = all
        @only = only
        @except = except
        @root = Pathname(root)
        @style = style
        @output = output
      end

      # Returns the failures as {"Trip" => "RecordInvalid: ..."}.
      def run
        excluded = find_models(@except)
        classes = selected_models - excluded
        draft_missing(classes, excluded)
        Records.reload
        failures = classes.to_h { |klass| [klass.name, Records.creation_error(klass)] }.compact
        report(classes.size, failures)
        failures
      end

      private

      def selected_models
        return find_models(@only) if @only.any?

        @all ? app_models : Catalyst::Testing.host_models.map(&:ar_model) | [Catalyst.config.user_class]
      end

      def app_models
        Rails.application.eager_load!
        ::ApplicationRecord.descendants.reject { |klass| klass.abstract_class? || klass.name.nil? || !klass.table_exists? }
          .reject { |klass| ENGINE_MODEL.match?(klass.name) }.sort_by(&:name)
      end

      def find_models(names)
        found = names.index_with { |name| name.to_s.safe_constantize }
        unknown = found.reject { |_name, klass| klass.is_a?(Class) && klass < ActiveRecord::Base }.keys
        raise ArgumentError, "Not a model: #{unknown.join(", ")}" if unknown.any?

        found.values
      end

      def draft_missing(classes, excluded)
        queue = classes.dup
        seen = excluded.to_set(&:name)
        while (klass = queue.shift)
          next if !seen.add?(klass.name) || Records.existing_name(klass)

          draft = FactoryDraft.new(klass, style: @style)
          queue.concat(draft.dependencies)
          write(draft)
        end
      end

      def write(draft)
        path = @root.join(draft.path)
        return @output.puts("exists   #{draft.path} (it has no :#{draft.name}, add it there)") if path.exist?

        path.dirname.mkpath
        path.write(draft.source)
        @output.puts("created  #{draft.path}")
      end

      def report(total, failures)
        @output.puts("\n#{total - failures.size} of #{total} models can be built")
        return if failures.empty?

        @output.puts("\nFix these #{failures.size}:")
        failures.each { |name, error| @output.puts("  #{name}: #{error}") }
      end
    end
  end
end

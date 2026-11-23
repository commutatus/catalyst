# frozen_string_literal: true

module RuboCop
  module Cop
    module CmAdmin
      # `actions only: [:history]` on a model without `has_paper_trail`
      # raises CmAdmin::Error on Rails.env.local? and is silently dropped
      # in production.
      #
      # @example
      #   # bad — model (or its ancestry) has no has_paper_trail
      #   actions only: %i[index history]
      #
      #   # good
      #   actions only: %i[index history]  # model declares has_paper_trail
      class HistoryAction < Base
        include Helpers

        MSG = "`actions only:` includes `:history` but the model lacks `has_paper_trail` — raises locally, dropped in production."
        RESTRICT_ON_SEND = %i[actions].freeze
        AR_BASES = %w[ApplicationRecord ActiveRecord::Base].freeze
        MAX_DEPTH = 5

        def on_send(node)
          return unless dsl_call?(node)

          pair = option_pair(node, :only)
          return unless pair&.value&.array_type?
          return unless pair.value.children.any? { |child| child.sym_type? && child.value == :history }

          path = processed_source.path
          return unless path&.include?("/concerns/cm_admin/")

          model_file = File.expand_path(File.join(File.dirname(path), "../..", File.basename(path)))
          return unless File.exist?(model_file)
          return unless paper_trail_in_ancestry(model_file) == false

          add_offense(pair.value)
        end

        private

        # true — paper_trail found; false — provably absent across the
        # resolvable ancestry; nil — can't prove (unresolvable superclass).
        def paper_trail_in_ancestry(file, depth = 0, seen = {})
          return nil if depth > MAX_DEPTH || seen[file]

          seen[file] = true
          source = File.read(file)
          return true if source.match?(/\bhas_paper_trail\b/)

          superclass = source[/\bclass\s+[\w:]+?\s*<\s*([\w:]+)/, 1]
          return source.match?(/\bclass\s/) ? false : nil if superclass.nil?
          return false if AR_BASES.include?(superclass)

          parent = model_file_for(superclass, models_root_of(file))
          parent ? paper_trail_in_ancestry(parent, depth + 1, seen) : nil
        end

        def models_root_of(file)
          File.dirname(file)
        end

        def model_file_for(const_name, models_dir)
          demodulized = const_name.split("::").last
          underscored = demodulized.gsub(/([a-z])([A-Z])/, "\\1_\\2").downcase
          basename = "#{underscored}.rb"
          Dir[File.join(models_dir, "**", basename)].first
        end
      end
    end
  end
end

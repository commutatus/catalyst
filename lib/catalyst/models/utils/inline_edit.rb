module Catalyst
  module Models
    module Utils
      module InlineEdit
        extend ActiveSupport::Concern

        INLINE_EDIT_TYPES = %i[input textarea toggle dropdown].freeze
        INLINE_EDITABLE_FIELD_TYPES = %i[string text integer decimal boolean enum badge].freeze

        # Normalizes the `inline_edit` DSL option into a hash:
        #   { type: :input | :textarea | :toggle | :dropdown, collection: [...], helper_method: :sym }
        #
        #   column :name, inline_edit: true
        #   column :status, inline_edit: { type: :dropdown }
        #   field :status, inline_edit: { type: :dropdown, collection: [["Draft", "draft"], ["Live", "published"]] }
        def normalize_inline_edit
          self.inline_edit = inline_editable_by_default? if inline_edit.nil?
          return if inline_edit == false

          if Catalyst::REJECTABLE_FIELDS.include?(field_name.to_s)
            raise ArgumentError, "#{field_name} cannot be edited inline"
          end

          config = inline_edit.is_a?(Hash) ? inline_edit.symbolize_keys : {}
          type = (config[:type].presence || default_inline_edit_type).to_sym

          unless INLINE_EDIT_TYPES.include?(type)
            raise ArgumentError,
              "Kindly select a valid inline_edit type like #{INLINE_EDIT_TYPES.sort.to_sentence(last_word_connector: ", or ")} " \
              "instead of #{type} for field #{field_name}"
          end
          unless INLINE_EDITABLE_FIELD_TYPES.include?(field_type&.to_sym)
            raise ArgumentError,
              "field_type #{field_type} does not support inline_edit for field #{field_name}. " \
              "Supported field types are #{INLINE_EDITABLE_FIELD_TYPES.sort.to_sentence(last_word_connector: ", or ")}"
          end

          self.inline_edit = {
            type:,
            collection: config[:collection].presence || config[:options],
            helper_method: config[:helper_method]
          }.compact
        end

        def inline_editable?
          inline_edit.present?
        end

        private

        def inline_editable_by_default?
          INLINE_EDITABLE_FIELD_TYPES.include?(field_type&.to_sym) &&
            Catalyst::REJECTABLE_FIELDS.exclude?(field_name.to_s)
        end

        def default_inline_edit_type
          case field_type&.to_sym
          when :boolean then :toggle
          when :enum, :badge then :dropdown
          when :text then :textarea
          else :input
          end
        end
      end
    end
  end
end

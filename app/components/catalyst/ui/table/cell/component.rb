module Catalyst
  module UI
    module Table
      # One read-only body cell: the formatted value (or a link wrapping it), the
      # drawer partial for drawer columns and the copy button.
      #
      # record:    the row
      # column:    Catalyst::TableColumn
      # url:       wraps the cell in a link when present
      # link_text: text for that link; defaults to the formatted value, then the url
      module Cell
        class Component < Catalyst::ApplicationComponent
          def initialize(record:, column:, url: nil, link_text: nil)
            @record = record
            @column = column
            @url = url
            @link_text = link_text
          end

          def link?
            @url.present?
          end

          def link_text
            @link_text.presence || value.presence || @url
          end

          def content_classes
            class_names(@column.css_class, "text-ellipsis": @column.truncate?)
          end

          # Outside catalyst views (component specs, Lookbook) the field helpers are
          # not mixed into the view context, so fall back to the raw attribute.
          def value
            return @value if defined?(@value)

            @value = if @column.renderable && helpers.respond_to?(:show_field_value)
              helpers.show_field_value(@record, @column.renderable)
            elsif @column.name.present?
              @record.public_send(@column.name)
            end
          end

          def drawer_partial
            @column.source.try(:drawer_partial) if @column.field_type == "drawer"
          end

          def copy_button?
            @column.renderable.respond_to?(:copyable) &&
              helpers.respond_to?(:display_copy_button?) &&
              helpers.display_copy_button?(@column.renderable, @record)
          end
        end
      end
    end
  end
end

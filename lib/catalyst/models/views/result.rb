module Catalyst
  module Models
    module Views
      # What View#load returns: the page of rows and the Pagy object that paged them.
      # `data` and `associated_model` keep the shape filter_by used to return, which
      # the card, layout and custom-action views still read.
      Result = Data.define(:rows, :pagy, :parent_record, :associated_model) do
        def initialize(rows:, pagy:, parent_record: nil, associated_model: nil)
          super
        end

        def data = rows

        # On list pages @ar_object is this result. It used to be an OpenStruct, so
        # `@ar_object.id` read as nil; the navbar, toolbar and bulk actions (and host
        # views) still rely on that.
        def id = nil

        def estimated_count? = pagy.vars[:estimated_count].present?

        # "23 users found", or "60,000+ users found" for a planner estimate.
        def count_text(records_name)
          noun = (pagy.count == 1) ? records_name.singularize : records_name.pluralize
          "#{ActiveSupport::NumberHelper.number_to_delimited(pagy.count.to_i)}#{"+" if estimated_count?} " \
            "#{noun.humanize.downcase} found"
        end
      end
    end
  end
end

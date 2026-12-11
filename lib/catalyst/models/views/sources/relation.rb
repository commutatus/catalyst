module Catalyst
  module Models
    module Views
      module Sources
        # Loads a view whose rows are an ActiveRecord relation (a model's policy scope,
        # a has_many association or a relation lambda): scopes, eager loads, sorts and
        # filters run in SQL, then the rows are paged.
        class Relation
          def initialize(view, records, sort_model:)
            @view = view
            @records = records
            @sort_model = sort_model
          end

          def load(params:, filter_params:, context:)
            records = @view.prepare(@records)
            records = sort(records, params, context)
            records = Catalyst::Models::Filter.filtered_data(filter_params, records, @view.effective_filters)
            paginate(records, page: params[:page], per_page: @view.page_size(context))
          end

          private

          def sort(records, params, context)
            # Grouped relations (dashboard reports) are sorted by the source that grouped them.
            return records if !@view.sorts_rows? || records.group_values.present?

            sort_params = params[:sort].respond_to?(:permit!) ? params[:sort].permit!.to_h : params[:sort]
            if @sort_model
              Catalyst::Models::Sort.apply_sorts(ct_model: @sort_model, sort_entity: @view, records:, sort_params:,
                ar_object: context.sort_context)
            else
              # A relation lambda with no catalyst model behind it: plain column orders.
              Catalyst::Models::Sort.applicable_sort_params(@view, sort_params, context.sort_context)
                .reduce(records) { |relation, (column, direction)| relation.order(column => direction) }
            end
          end

          def paginate(records, page:, per_page:)
            return Sources::Array.new(@view, records.to_a).paginate(page:, per_page:) if records.group_values.present?

            estimated = estimated_count(records)
            count = estimated || records.count(:all)
            vars = {count:, page: page.presence || 1, items: per_page}
            vars[:estimated_count] = true if estimated
            pagy = Pagy.new(**vars)
            [pagy, records.offset(pagy.offset).limit(pagy.items)]
          end

          # Past Catalyst.config.count_threshold, the total comes from the planner estimate
          # (Catalyst::RecordRelation#fast_count) instead of a COUNT(*).
          def estimated_count(records)
            threshold = Catalyst.config.count_threshold
            return if threshold.blank?

            estimate = records.fast_count
            estimate if estimate && estimate >= threshold
          end
        end
      end
    end
  end
end

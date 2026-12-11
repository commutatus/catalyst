module Catalyst
  module Models
    module Views
      # What differs between the pages that render the same view: who is looking, what
      # the rows link to, which actions the rows offer and how the page is paged. The
      # page's action service (or partial) builds it once; the view component reads only
      # this, never @model, params or Current.
      #
      # viewer:           user display_if lambdas are evaluated for
      # parent_record:    the record a has_many tab lists children of
      # sort_context:     object sort display_if lambdas receive
      # per_page:         page size; nil falls back to the view's own, then DEFAULT_PER_PAGE
      # selected_columns: columns in page-view order; nil shows the view's viewable columns
      # hidden_columns:   columns kept in the DOM with d-none (manage columns)
      # record_link:      lambda (record, column) -> href for the first cell, or nil
      # link_text:        lambda (record, column) -> text for that link
      # actions_model:    Catalyst::Model powering the per-row actions dropdown
      # selectable:       render the bulk-select checkbox column
      # bulk_actions:     actions for the hidden bulk-action bar
      # bulk_action_bar:  lambda -> html for that bar
      # records_name:     noun for "23 users found"; nil hides the count
      # turbo_frame:      frame the pager links target
      # storage_key:      index-preference key the per-page dropdown saves to
      # paginate:         :always, :when_multiple_pages or :never
      # empty_message:    row rendered when there are no rows
      PAGINATE_MODES = %i[always when_multiple_pages never].freeze

      Context = Data.define(:viewer, :parent_record, :sort_context, :per_page, :selected_columns, :hidden_columns,
        :record_link, :link_text, :actions_model, :selectable, :bulk_actions, :bulk_action_bar, :records_name,
        :turbo_frame, :storage_key, :paginate, :empty_message) do
        def initialize(viewer: nil, parent_record: nil, sort_context: nil, per_page: nil, selected_columns: nil,
          hidden_columns: [], record_link: nil, link_text: nil, actions_model: nil, selectable: false,
          bulk_actions: [], bulk_action_bar: nil, records_name: nil, turbo_frame: nil, storage_key: nil,
          paginate: :always, empty_message: nil)
          raise ArgumentError, "paginate must be one of #{PAGINATE_MODES.join(", ")}" unless PAGINATE_MODES.include?(paginate)

          super
        end
      end
    end
  end
end

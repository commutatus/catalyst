module Catalyst
  class FetchOptionsController < ResourceController
    def index
      config = Catalyst::Models::FetchConfig.from_signed(params[:config])
      return head :not_found unless config

      page = Integer(params[:page], exception: false)&.clamp(1..) || 1
      return render_table(config, page) if config.table

      @pagy, records = config.fetch_results(search: params[:search], params:, page:)

      @option_pairs = config.option_pairs(records)
      return render json: @option_pairs unless turbo_frame_request?

      @multiple = params[:multiple] == "true"
      @next_page_url = "#{request.path}?#{request.query_parameters.merge(page: @pagy.next).to_query}" if @pagy&.next
      render :index, layout: false
    end

    private

    # A table_select's page of rows, rendered into its Turbo Frame by the same
    # RecordsTable component the form uses. Without signed columns the table shows
    # the index columns of the config's catalyst model.
    def render_table(config, page)
      @table = config.table
      @per_page = Integer(params[:per_page], exception: false)&.clamp(1..100) ||
        Catalyst::UI::Pagination::Component.default_per_page
      @pagy, @records = config.fetch_results(search: params[:search], params:, page:, items: @per_page)
      @columns = @table[:columns].presence ||
        Array(Catalyst::Model.find_by(name: config.model)&.available_fields&.dig(:index))
      render :table, layout: false, formats: :html
    end
  end
end

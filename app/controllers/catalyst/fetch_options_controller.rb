module Catalyst
  class FetchOptionsController < ResourceController
    def index
      config = Catalyst::Models::FetchConfig.from_signed(params[:config])
      return head :not_found unless config

      page = Integer(params[:page], exception: false)&.clamp(1..) || 1

      if config.table_columns.present?
        per_page = Integer(params[:per_page], exception: false)&.clamp(1..100) ||
          Catalyst::Models::FetchConfig.default_table_per_page
        @pagy, records = config.fetch_results(search: params[:search], params:, page:, items: per_page)
        return render json: {
          rows: records.map { |record| table_row(config, record) },
          pagination: view_context.render(Catalyst::UI::Pagination::Component.new(pagy: @pagy, per_page:))
        }
      end

      @pagy, records = config.fetch_results(search: params[:search], params:, page:)

      @option_pairs = config.option_pairs(records)
      return render json: @option_pairs unless turbo_frame_request?

      @multiple = params[:multiple] == "true"
      @next_page_url = "#{request.path}?#{request.query_parameters.merge(page: @pagy.next).to_query}" if @pagy&.next
      render :index, layout: false
    end

    private

    def table_row(config, record)
      {value: record.public_send(config.value_method), cells: table_cells(config, record)}
    end

    # Cells match the signed column names against the model's index fields so
    # they get the same formatting as a server-rendered table; unknown names
    # fall back to a plain attribute read (custom column procs/methods).
    def table_cells(config, record)
      index_fields = Array(Catalyst::Model.find_by(name: config.model)&.available_fields&.dig(:index))
      config.table_columns.map do |name|
        field = index_fields.find { |candidate| candidate.field_name.to_s == name }
        field ? show_field_value(record, field) : record.public_send(name)
      end
    end
  end
end

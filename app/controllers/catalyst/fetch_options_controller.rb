module Catalyst
  class FetchOptionsController < ResourceController
    def index
      config = Catalyst::Models::FetchConfig.from_signed(params[:config])
      return head :not_found unless config

      page = Integer(params[:page], exception: false)&.clamp(1..) || 1
      @pagy, records = config.fetch_results(search: params[:search], params:, page:)
      @option_pairs = config.option_pairs(records)
      return render json: @option_pairs unless turbo_frame_request?

      @multiple = params[:multiple] == "true"
      @next_page_url = "#{request.path}?#{request.query_parameters.merge(page: @pagy.next).to_query}" if @pagy&.next
      render :index, layout: false
    end
  end
end

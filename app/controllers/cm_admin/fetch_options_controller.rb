module CmAdmin
  class FetchOptionsController < ResourceController
    def index
      config = CmAdmin::Models::FetchConfig.from_signed(params[:config])
      return head :not_found unless config

      records = config.fetch_results(search: params[:search], params:)
      render json: config.option_pairs(records)
    end
  end
end

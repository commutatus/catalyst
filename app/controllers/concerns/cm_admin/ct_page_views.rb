module CmAdmin
  module CtPageViews
    extend ActiveSupport::Concern

    def list_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      saved_views = page_views_for(@model.name, params[:associated_ar_model_name]).search_filter(params[:search])

      render_page_view_list(saved_views)
    end

    def create_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      ct_page_view = CtPageView.create!(ct_page_view_params)

      redirect_to ct_page_view.apply_url
    end

    def destroy_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      ct_page_view = CtPageView.find_by!(id: params[:id], owner: Current.user)
      ct_page_view.destroy

      if params[:ct_page_view].to_s == ct_page_view.id.to_s
        redirect_to cm_admin.send("cm_index_#{ct_page_view.ar_model_name.underscore}_path")
      else
        saved_views = page_views_for(ct_page_view.ar_model_name, ct_page_view.associated_ar_model_name)
        render_page_view_list(saved_views)
      end
    end

    private

    def set_current_ct_page_view
      return if params[:ct_page_view].blank?

      @current_ct_page_view = CtPageView.find_by(id: params[:ct_page_view], owner: Current.user)
    end

    def page_views_for(ar_model_name, associated_ar_model_name)
      CtPageView.where(
        owner: Current.user,
        ar_model_name: ar_model_name,
        associated_ar_model_name: associated_ar_model_name
      ).order(updated_at: :desc)
    end

    def render_page_view_list(saved_views)
      render turbo_stream: turbo_stream.replace(
        'ct_page_views_content',
        partial: 'cm_admin/page_view/ct_page_view_list',
        locals: { saved_views: saved_views, current_ct_page_view: @current_ct_page_view }
      )
    end

    def ct_page_view_params
      permitted = params.require(:ct_page_view).permit(
        :name, :ar_model_name, :associated_ar_model_name, :filter_params, :sort_params
      )

      {
        name: permitted[:name],
        ar_model_name: permitted[:ar_model_name],
        associated_ar_model_name: permitted[:associated_ar_model_name],
        owner: Current.user,
        filter_params: parse_json_param(permitted[:filter_params]),
        sort_params: parse_json_param(permitted[:sort_params])
      }
    end

    def parse_json_param(value)
      return {} if value.blank?

      JSON.parse(value)
    rescue JSON::ParserError
      {}
    end
  end
end

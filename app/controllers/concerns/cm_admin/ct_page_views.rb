module CmAdmin
  module CtPageViews
    extend ActiveSupport::Concern

    def list_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      set_current_ct_page_view

      saved_views = page_views_for(@model.name, params[:associated_ar_model_name]).search_filter(params[:search])

      render_page_view_list(saved_views)
    end

    def create_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      ct_page_view = CtPageView.create!(ct_page_view_params)

      redirect_to ct_page_view.apply_url(request.referrer)
    end

    def update_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      set_current_ct_page_view

      ct_page_view = CtPageView.find_by!(id: params[:id], owner: Current.user)
      ct_page_view.update!(params.require(:ct_page_view).permit(:name, :is_default))

      saved_views = page_views_for(ct_page_view.ar_model_name, ct_page_view.associated_ar_model_name)
      render_page_view_list(saved_views)
    end

    def destroy_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      set_current_ct_page_view

      ct_page_view = CtPageView.find_by!(id: params[:id], owner: Current.user)
      ct_page_view.destroy

      if params[:current_ct_page_view_id].to_s == ct_page_view.id.to_s
        redirect_to ct_page_view.cleared_url(request.referrer)
      else
        saved_views = page_views_for(ct_page_view.ar_model_name, ct_page_view.associated_ar_model_name)
        render_page_view_list(saved_views)
      end
    end

    def duplicate_ct_page_view
      @model = Model.find_by({ name: controller_name.classify })
      set_current_ct_page_view

      ct_page_view = CtPageView.find_by!(id: params[:id], owner: Current.user)
      ct_page_view.dup.tap do |copy|
        copy.name = "Copy of #{ct_page_view.name}"
        copy.is_default = false
      end.save!

      saved_views = page_views_for(ct_page_view.ar_model_name, ct_page_view.associated_ar_model_name)
      render_page_view_list(saved_views)
    end

    private

    def set_current_ct_page_view
      @current_ct_page_view = CtPageView.find_by(id: params[:current_ct_page_view_id], owner: Current.user)

      Pagy::VARS[:items] = @current_ct_page_view&.records_per_page || ::DEFAULT_PER_PAGE

      @available_fields = @model.available_fields[@action&.name] || []

      visible_columns = @current_ct_page_view&.visible_columns
      hidden_columns = @current_ct_page_view&.hidden_columns

      if (visible_columns.blank? && hidden_columns.blank?) || @action.blank?
        @selected_columns = @available_fields
        @hidden_columns = []
        return
      end

      available_field_names = @available_fields.map { |field| field.field_name.to_s }

      visible_columns = visible_columns & available_field_names
      hidden_columns = hidden_columns & available_field_names

      new_fields = available_field_names - (visible_columns + hidden_columns)

      @selected_columns = visible_columns.map do |column_name|
        @available_fields.select { |field| field.field_name.to_s == column_name }
      end.flatten
      @selected_columns += @available_fields.select { |field| new_fields.include?(field.field_name.to_s) }

      @hidden_columns = hidden_columns.map do |column_name|
        @available_fields.select { |field| field.field_name.to_s == column_name }
      end.flatten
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
        :name, :ar_model_name, :associated_ar_model_name, :filter_params, :sort_params,
        :visible_columns, :hidden_columns, :records_per_page, :view_type
      )

      visible_columns = parse_json_param(permitted[:visible_columns], default: [])
      hidden_columns = parse_json_param(permitted[:hidden_columns], default: [])

      {
        name: permitted[:name],
        ar_model_name: permitted[:ar_model_name],
        associated_ar_model_name: permitted[:associated_ar_model_name],
        owner: Current.user,
        filter_params: parse_json_param(permitted[:filter_params]),
        sort_params: parse_json_param(permitted[:sort_params]),
        visible_columns: visible_columns,
        hidden_columns: hidden_columns - visible_columns,
        records_per_page: permitted[:records_per_page].to_i.positive? ? permitted[:records_per_page].to_i : ::DEFAULT_PER_PAGE,
        view_type: permitted[:view_type].to_s.delete_suffix('_view').presence_in(CtPageView.view_types.keys) || 'table'
      }
    end

    def parse_json_param(value, default: {})
      return default if value.blank?

      parsed = JSON.parse(value)
      parsed.is_a?(default.class) ? parsed : default
    rescue JSON::ParserError
      default
    end
  end
end

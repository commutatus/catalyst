module CmAdmin
  module ProgressiveForm
    extend ActiveSupport::Concern

    SESSION_KEY_PREFIX = 'cm_admin_progressive_form'.freeze

    def progressive_form?
      @current_action&.progressive?
    end

    def progressive_form_state
      return {} unless progressive_form?

      session[progressive_form_key] || {}
    end

    def progressive_form_attributes(form_params)
      state = progressive_form_state.merge(resource_params(form_params).to_h)
      session[progressive_form_key] = state
      state
    end

    def progressive_form_params(form_params)
      ar_object = @model.ar_model.name.classify.constantize.new(progressive_form_state)
      ar_object.assign_attributes(progressive_form_attributes(form_params))
      @ar_object = ar_object
    end

    def progressive_form_responder(form_params)
      step_index = form_params[:step].to_i
      return redirect_to(progressive_form_url([step_index - 1, 0].max)) if form_params[:wizard_action_back].present?

      unless step_valid?(step_index)
        flash.now[:alert] = 'Please correct the errors before continuing'
        render(progressive_form_view, status: :unprocessable_entity)
        return
      end

      return advance_to_next_step(step_index) unless last_progressive_step?(step_index)

      resource_identifier
      resource_responder
      clear_progressive_state if @ar_object.errors.empty?
    end

    def save_progressive_step_index(step_index)
      session[progressive_step_key] = step_index
    end

    def saved_progressive_step_index
      session[progressive_step_key]&.to_i
    end

    def progressive_form_url(step_index)
      "#{progressive_form_path}?step=#{step_index}"
    end

    def progressive_form_view
      @current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
    end

    def clear_progressive_state
      session.delete(progressive_form_key)
      session.delete(progressive_step_key)
    end

    def clear_progressive_form
      model_name = params[:model_name]
      action_name = params[:action_name]
      return head(:ok) unless model_name && action_name

      prefix = "#{SESSION_KEY_PREFIX}_#{model_name}_#{action_name}_#{params[:record_id] || 'new'}"
      session.delete(:"#{prefix}")
      session.delete(:"#{prefix}_step")
      head :ok
    end

    def prepare_progressive_form
      return unless progressive_form?

      if params[:step].present?
        save_progressive_step_index(params[:step].to_i)
        clear_progressive_state if params[:step].to_i.zero?
      elsif saved_progressive_step_index.blank?
        clear_progressive_state
      end
    end

    def redirect_to_saved_step?
      progressive_form? && params[:step].blank? && saved_progressive_step_index.present?
    end

    private

    def last_progressive_step?(step_index)
      step_index >= @current_action.steps.length - 1
    end

    def advance_to_next_step(step_index)
      save_progressive_step_index(step_index + 1)
      redirect_to(progressive_form_url(step_index + 1))
    end

    def step_valid?(step_index)
      @ar_object.valid?
      step_fields = @current_action.steps[step_index].field_names
      attributes_to_delete = @ar_object.errors.map(&:attribute).reject { |attr| step_fields.include?(attr.to_sym) }
      attributes_to_delete.each { |attr| @ar_object.errors.delete(attr) }
      @ar_object.errors.empty?
    end

    def progressive_form_path
      if @current_action.name == 'new'
        cm_admin.send("cm_new_#{@model.name.underscore}_path")
      else
        cm_admin.send("cm_edit_#{@model.name.underscore}_path", params[:id])
      end
    end

    def progressive_session_prefix
      "#{SESSION_KEY_PREFIX}_#{@model.name.underscore}_#{@current_action.name}_#{params[:id] || 'new'}"
    end

    def progressive_form_key
      :"#{progressive_session_prefix}"
    end

    def progressive_step_key
      :"#{progressive_session_prefix}_step"
    end
  end
end

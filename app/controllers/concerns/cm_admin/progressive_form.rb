module CmAdmin
  # Extracted from ResourceController so the progressive-form flow can be
  # tested and extended independently of the regular CRUD actions.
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

    def progressive_form_attributes(params)
      state = progressive_form_state.merge(resource_params(params).to_h)
      session[progressive_form_key] = state
      state
    end

    def progressive_form_params(params)
      @ar_object = @model.ar_model.name.classify.constantize.new(progressive_form_state)
      @ar_object.assign_attributes(progressive_form_attributes(params))
    end

    def progressive_form_responder(params)
      step_index = params[:step].to_i
      @model.current_action = @current_action
      return redirect_to progressive_form_url(step_index - 1) if params[:wizard_action_back].present?

      unless progressive_step_valid?(step_index)
        render progressive_form_view, alert: 'Please correct the errors before continuing', status: :unprocessable_entity
        return
      end

      return advance_to_next_step(step_index) unless final_progressive_step?(step_index)

      resource_identifier
      resource_responder
      clear_progressive_form_state if @ar_object.persisted?
    end

    def save_progressive_step_index(step_index)
      session[progressive_step_key] = step_index
    end

    def saved_progressive_step_index
      session[progressive_step_key]&.to_i
    end

    def clear_progressive_form_state
      session.delete(progressive_form_key)
      session.delete(progressive_step_key)
    end

    private

    def final_progressive_step?(step_index)
      step_index >= @current_action.steps.length - 1
    end

    def advance_to_next_step(step_index)
      save_progressive_step_index(step_index + 1)
      redirect_to progressive_form_url(step_index + 1)
    end

    # Validates the whole resource, then keeps only the errors that belong to
    # fields declared in the current step, so earlier/later steps can't block
    # progress before their own fields have been filled in.
    def progressive_step_valid?(step_index)
      @ar_object.valid?
      current_step_fields = @current_action.steps[step_index].field_names
      @ar_object.errors.map(&:attribute).each do |attribute|
        @ar_object.errors.delete(attribute) unless current_step_fields.include?(attribute.to_sym)
      end
      @ar_object.errors.empty?
    end

    def progressive_form_url(step_index)
      "#{progressive_form_path}?step=#{step_index}"
    end

    def progressive_form_path
      if @current_action.name == 'new'
        cm_admin.send("cm_new_#{@model.name.underscore}_path")
      else
        cm_admin.send("cm_edit_#{@model.name.underscore}_path", params[:id])
      end
    end

    def progressive_form_view
      @current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
    end

    def progressive_form_session_prefix
      "#{SESSION_KEY_PREFIX}_#{@model.name.underscore}_"
    end

    def progressive_form_key
      :"#{progressive_form_session_prefix}#{@current_action.name}_#{params[:id] || 'new'}"
    end

    def progressive_step_key
      :"#{progressive_form_session_prefix}step_#{@current_action.name}_#{params[:id] || 'new'}"
    end
  end
end

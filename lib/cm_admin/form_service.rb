module CmAdmin
  class FormService
    SESSION_KEY_PREFIX = 'cm_admin_progressive_form'.freeze

    delegate :params, :session, to: :@controller

    def initialize(controller)
      @controller = controller
    end

    # ── public API (called from controller) ──────────────────────────

    def progressive_form?
      current_action&.progressive?
    end

    def progressive_form_state
      return {} unless progressive_form?

      session[form_key] || {}
    end

    def progressive_form_attributes(params)
      state = progressive_form_state.merge(@controller.send(:resource_params, params).to_h)
      session[form_key] = state
      state
    end

    def progressive_form_params(params)
      ar_object = model.ar_model.name.classify.constantize.new(progressive_form_state)
      ar_object.assign_attributes(progressive_form_attributes(params))
      @controller.instance_variable_set(:@ar_object, ar_object)
    end

    def progressive_form_responder(params)
      step_index = params[:step].to_i
      return @controller.redirect_to(form_url([step_index - 1, 0].max)) if params[:wizard_action_back].present?

      unless step_valid?(step_index)
        @controller.flash.now[:alert] = 'Please correct the errors before continuing'
        @controller.render(form_view, status: :unprocessable_entity)
        return
      end

      return advance_to_next_step(step_index) unless last_step?(step_index)

      @controller.send(:resource_identifier)
      @controller.send(:resource_responder)
      clear_state if @controller.instance_variable_get(:@ar_object).errors.empty?
    end

    # ── step navigation ──────────────────────────────────────────────

    def save_progressive_step_index(step_index)
      session[step_key] = step_index
    end

    def saved_progressive_step_index
      session[step_key]&.to_i
    end

    def form_url(step_index)
      "#{form_path}?step=#{step_index}"
    end

    def form_view
      current_action.name == 'new' ? '/cm_admin/main/new' : '/cm_admin/main/edit'
    end

    def clear_state
      session.delete(form_key)
      session.delete(step_key)
    end

    def self.clear_session(session, model_name, action_name, record_id)
      prefix = "#{SESSION_KEY_PREFIX}_#{model_name}_#{action_name}_#{record_id || 'new'}"
      session.delete(:"#{prefix}")
      session.delete(:"#{prefix}_step")
    end

    private

    # ── controller accessors ─────────────────────────────────────────

    def current_action
      @controller.instance_variable_get(:@current_action)
    end

    def model
      @controller.instance_variable_get(:@model)
    end

    # ── step logic ───────────────────────────────────────────────────

    def last_step?(step_index)
      step_index >= current_action.steps.length - 1
    end

    def advance_to_next_step(step_index)
      save_progressive_step_index(step_index + 1)
      @controller.redirect_to(form_url(step_index + 1))
    end

    def step_valid?(step_index)
      ar_object = @controller.instance_variable_get(:@ar_object)
      ar_object.valid?
      step_fields = current_action.steps[step_index].field_names
      attributes_to_delete = ar_object.errors.map(&:attribute).reject { |attr| step_fields.include?(attr.to_sym) }
      attributes_to_delete.each { |attr| ar_object.errors.delete(attr) }
      ar_object.errors.empty?
    end

    # ── paths & keys ─────────────────────────────────────────────────

    def form_path
      cm_admin = @controller.send(:cm_admin)
      if current_action.name == 'new'
        cm_admin.send("cm_new_#{model.name.underscore}_path")
      else
        cm_admin.send("cm_edit_#{model.name.underscore}_path", params[:id])
      end
    end

    def session_prefix
      "#{SESSION_KEY_PREFIX}_#{model.name.underscore}_#{current_action.name}_#{params[:id] || 'new'}"
    end

    def form_key
      :"#{session_prefix}"
    end

    def step_key
      :"#{session_prefix}_step"
    end
  end
end

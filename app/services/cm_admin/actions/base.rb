module CmAdmin
  module Actions
    class Base
      include RecordHelpers
      include Filtering
      include DrawerHelpers
      include PageViewHelpers
      include ProgressiveFormHelpers

      Result = Struct.new(:ar_object, :redirect_url, :success, :error_message, :progressive, keyword_init: true)

      def initialize(action:, ar_model:, params:, controller:)
        @action = action
        @ar_model = ar_model
        @params = params
        @controller = controller
      end

      # == Responders ==

      def resource_responder
        controller.respond_to do |format|
          if ar_object.save
            clear_progressive_state if current_action && %w[new edit].include?(current_action.name)
            base_redirect_url = if current_action.redirect_to.present?
                                  current_action.redirect_to.call(ar_object)
                                elsif %w[submit_and_add_another save_and_continue].include?(params['commit_action'])
                                  request.referrer
                                elsif params['referrer']
                                  params['referrer']
                                else
                                  cm_admin.send("cm_show_#{model.name.underscore}_path", ar_object)
                                end
            redirect_url = append_cm_bc_to_redirect_url(base_redirect_url)
            attachment_destroy_ids = (Array(params['attachment_destroy_ids']) + progressive_attachment_destroy_ids).uniq
            ActiveStorage::Attachment.where(id: attachment_destroy_ids).destroy_all if attachment_destroy_ids.any?
            success = if current_action&.name == 'new' && params['commit_action'] == 'submit_and_add_another'
                        show_path = cm_admin.send("cm_show_#{model.name.underscore}_path", ar_object)
                        "#{model&.formatted_name} was created. <a class='toast-link' href='#{show_path}' target='_blank'>View now.</a>".html_safe
                      elsif current_action&.name == 'new'
                        "#{model&.formatted_name} was created."
                      elsif current_action&.name == 'edit'
                        "#{model&.formatted_name} was updated"
                      else
                        "#{ctrl_action&.formatted_name} #{model&.formatted_name} was successful"
                      end
            format.html { controller.redirect_to redirect_url, allow_other_host: true, flash: { success: } }
            name = if ar_object.respond_to?(:formatted_name)
                     ar_object.formatted_name
                   elsif ar_object.respond_to?(:name)
                     ar_object.name
                   else
                     ar_object&.id
                   end
            if params['commit_action'] == 'save_and_continue'
              base_reload_url = cm_admin.send("cm_edit_#{model.name.underscore}_path", ar_object)
              reload_url = append_cm_bc_to_redirect_url(base_reload_url)
            end
            format.json { controller.render json: { message: success, data: { id: ar_object&.id, name: }, reload_url: }, status: :ok }
          else
            format.html do
              if progressive_form?
                flash.now[:alert] = 'Please correct the errors before continuing'
                controller.render progressive_form_view, status: :unprocessable_entity
              else
                controller.render '/cm_admin/main/new',
                                  alert: "#{ctrl_action&.formatted_name} #{model&.formatted_name} was unsuccessful"
              end
            end
            format.json do
              formatted_error_response = ar_object.errors.full_messages.join(',')
              controller.render json: { message: formatted_error_response }, status: :unprocessable_entity
            end
          end
        end
      rescue StandardError => e
        controller.respond_to do |format|
          format.html { controller.redirect_to request.referrer || cm_admin.send("cm_index_#{model.name.underscore}_path"), alert: e.message }
          format.json { controller.render json: { message: e.message }, status: :unprocessable_entity }
        end
      end

      def append_cm_bc_to_redirect_url(redirect_url)
        return redirect_url if redirect_url.blank? || params[:cm_bc].blank?

        controller.send(:append_cm_bc_to_url, redirect_url, controller.send(:normalize_cm_bc, params[:cm_bc]))
      end

      private

      attr_reader :action, :ar_model, :params, :controller

      def model = controller.instance_variable_get(:@model)
      def current_action = controller.instance_variable_get(:@current_action)
      def ctrl_action = controller.instance_variable_get(:@action)
      def ar_object = controller.instance_variable_get(:@ar_object)
      def associated_model = controller.instance_variable_get(:@associated_model)
      def associated_ar_object = controller.instance_variable_get(:@associated_ar_object)
      def applied_filter_params = controller.instance_variable_get(:@applied_filter_params)
      def current_ct_page_view = controller.instance_variable_get(:@current_ct_page_view)
      def session = controller.session
      def request = controller.request
      def flash = controller.flash
      def cm_admin = controller.send(:cm_admin)

      def assign_ivar(name, value) = controller.instance_variable_set(name, value)
    end
  end
end

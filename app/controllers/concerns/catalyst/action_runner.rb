module Catalyst
  module ActionRunner
    extend ActiveSupport::Concern

    include Catalyst::ApplicationHelper

    private

    def run_action(service_class, params, name: nil)
      @model ||= current_model if respond_to?(:current_model, true)
      @current_action = Catalyst::Models::Action.find_by(@model, name:) if name
      service_class = Catalyst::Actions::Progressive if progressive_form_action?
      service = service_class.new(action: @current_action || @action, ar_model: @model&.ar_model, params:, controller: self)
      render_result(service.call)
    end

    # Inline edits PATCH through the regular update action even when the
    # record's edit form is progressive — they are single-field JSON updates,
    # not wizard submissions.
    def progressive_form_action?
      return false if params[:inline_field].present?

      @current_action&.progressive? && @current_action.name.in?(%w[new edit])
    end

    def render_result(result)
      return head(result.head) if result.head
      return redirect_to(result.redirect_url) if result.redirect_url
      return if result.formats.nil?

      respond_to do |format|
        result.formats.each { |type, options| format.public_send(type) { render_options(options) } }
      end
    end

    def render_options(options)
      options = options.respond_to?(:call) ? options.call : options.dup
      options.delete(:flash_alerts)&.each { |alert| set_alert(**alert) }
      options.delete(:banners)&.each { |key, banner| flash[key] = render_alert_flash(**banner) }
      escape_flash_options(options)
      stream = options.delete(:stream)
      if stream
        render turbo_stream: turbo_stream.public_send(stream[:action], stream[:target], **stream.except(:action, :target)), **options
      elsif options.key?(:redirect_to)
        redirect_to options.delete(:redirect_to), **options
      elsif options.key?(:redirect_back_or_to)
        redirect_back_or_to options.delete(:redirect_back_or_to), **options
      else
        render(*Array(options.delete(:render)), **options)
      end
    end

    # Flashes are printed as HTML, and these may hold exception or validation messages.
    def escape_flash_options(options)
      %i[alert notice].each { |key| options[key] = ERB::Util.html_escape(options[key]) if options[key].present? }
      options[:flash] = options[:flash].transform_values { |message| ERB::Util.html_escape(message) } if options[:flash].present?
    end

    def set_alert(type:, header:, message:, icon:)
      raise ArgumentError, "Invalid alert type" unless %i[success error].include?(type)

      status = (type == :success) ? "successful" : "unsuccessful"
      alert_header = header.presence || "#{@action&.formatted_name || "Action"} was #{status}"
      if @action&.alert_type&.to_sym == :banner
        flash[:"custom_action_#{type}"] = render_alert_flash(header: alert_header, body: message, icon:)
      else
        flash_type = (type == :success) ? :success : :alert
        flash[flash_type] = set_flash_alert_content(header: alert_header, message:, icon:)
      end
    end

    def set_flash_alert_content(header:, message: nil, icon: nil)
      tags = ActionController::Base.helpers
      tags.content_tag(:div) do
        tags.safe_join([
          tags.content_tag(:span, tags.content_tag(:i, nil, class: icon), class: "mr-2 me-2"),
          tags.content_tag(:span, header),
          (tags.content_tag(:div, message) if message.present?)
        ].compact)
      end
    end
  end
end

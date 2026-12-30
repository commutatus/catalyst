module Catalyst
  module Mcp
    # Runs a custom field's helper outside an admin request and returns the text the admin page would show.
    class HelperView
      class << self
        def text(helper_method, record, field_name)
          html = view.public_send(helper_method, record, field_name)
          html.nil? ? nil : Nokogiri::HTML5.fragment(html.to_s).text.squish
        end

        private

        def view
          Catalyst::Current.mcp_view ||= controller.view_context
        end

        def controller
          Catalyst::RequestsController.new.tap do |controller|
            controller.set_request!(ActionDispatch::Request.new(Rack::MockRequest.env_for("/")))
            controller.set_response!(ActionDispatch::Response.new)
            controller.define_singleton_method(:current_user) { ::Current.user }
          end
        end
      end
    end
  end
end

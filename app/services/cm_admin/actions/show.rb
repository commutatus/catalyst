module CmAdmin
  module Actions
    class Show < Base
      def call
        prepare_resource(fetch_record_from_show_scope)
        render_page do
          html = if request.xhr?
            {partial: "/cm_admin/main/show_content", locals: {via_xhr: true}}
          else
            {render: "/cm_admin/main/#{controller.action_name}"}
          end
          {html:, json: -> { {json: ar_object.to_builder.target!} }}
        end
      end
    end
  end
end

module Catalyst
  module Actions
    class Export < Base
      Result = Struct.new(:file_export, :error, :formats, :head, :redirect_url)

      def call
        export_params = params.to_unsafe_h.slice(:select_all, :class_name, :associated_class_name, :parent_id, :child_records,
          :action_name, :table_source_method, :filters, :url, :selected_ids, :calendar_day,
          :sort, :sort_column, :sort_direction, :sort_datatype, :columns)
        ::Catalyst::ExportRequest.authorize!(export_params)
        associated_model_name = params[:associated_class_name].presence || params[:class_name]
        file_export = ::Catalyst::FileExport.create!(associated_model_name:, exported_by: ::Current.user, expires_at: DateTime.now + 1.day,
          params: export_params, action_name: "export", url: params[:url])
        Result.new(file_export:, formats: formats_for(file_export))
      rescue ::Catalyst::NotAuthorizedError => e
        rejected(e, "You are not authorized to export this data.", :forbidden)
      rescue ::Catalyst::ExportRequest::InvalidRequest => e
        rejected(e, "This export request is not valid.", :unprocessable_content)
      rescue => e
        Catalyst.report_error(e, params:)
        Result.new(error: e, formats: formats_for)
      end

      private

      def rejected(error, message, status)
        Result.new(error:, formats: {
          html: {plain: message, status:},
          json: {json: {error: message}, status:}
        })
      end

      # Deferred so the formats are only built when ActionRunner renders them —
      # callers that only inspect #file_export/#error don't need a controller.
      def formats_for(file_export = nil)
        {html: -> { {redirect_to: redirect_path, banners: banners_for(file_export)} }}
      end

      def banners_for(file_export)
        if file_export.blank?
          {
            custom_action_error: {
              header: "Export Failed",
              body: "There was an error creating your export request. Please try again.",
              icon: "fa-solid fa-circle-xmark"
            }
          }
        else
          {
            custom_action_success: {
              header: "Export Queued",
              body: helpers.safe_join([
                "You'll receive the exported file in the File Exports tab and your email shortly. ",
                helpers.link_to("View the File Export record.", catalyst.ct_show_ct_file_export_path(file_export))
              ]),
              icon: "fa fa-check-circle"
            }
          }
        end
      end

      def redirect_path
        request.referrer || catalyst.ct_index_ct_file_export_path
      end
    end
  end
end

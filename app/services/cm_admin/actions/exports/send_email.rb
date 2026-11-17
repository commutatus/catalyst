module CmAdmin
  module Actions
    module Exports
      class SendEmail < Base
        def call
          result = Actions::Export.new(action:, ar_model:, params:, controller:).call

          respond(html: {redirect_to:, banners: banners_for(result)})
        end

        private

        def banners_for(result)
          if result.error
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
                body: "You'll receive the exported file in the File Exports tab and your email shortly.
                      <a href='#{cm_admin.cm_show_ct_file_export_path(result.file_export)}'>View the File Export record.</a>",
                icon: "fa fa-check-circle"
              }
            }
          end
        end

        def redirect_to
          request.referrer || cm_admin.cm_index_ct_file_export_path
        end
      end
    end
  end
end

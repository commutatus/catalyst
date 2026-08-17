module CmAdmin
  module Actions
    class Bulk < Base
      Result = Struct.new(:successful_records, :failed_records, :redirect_url, :action_name, :execution_mode, keyword_init: true)

      def call
        processor = CmAdmin::BulkActionProcessor.new(action, model, params)
        execution_mode = action.execution_mode.to_sym
        if execution_mode == :bulk
          processor.perform_bulk_action
        else
          processor.perform_individual_action
        end

        redirect_url = URI.parse(controller.request.referrer)
        query_params = URI.decode_www_form(redirect_url.query || '').to_h
        selected_ids = params[:selected_ids]&.split(',') || []
        valid_ids = controller.send(:validate_selected_ids, selected_ids, redirect_url)
        query_params['selected_ids'] = valid_ids.join(',') if valid_ids.present?
        query_params.delete('selected_ids') if valid_ids.blank?

        failed_ids = processor.invalid_records.map(&:failed_id).flatten.map(&:to_i)
        valid_failed_ids = (failed_ids & valid_ids.map(&:to_i)).join(',')
        query_params['selected_ids'] = valid_failed_ids if valid_failed_ids.present?
        redirect_url.query = URI.encode_www_form(query_params)

        Result.new(successful_records: processor.success_records,
                   failed_records: processor.invalid_records,
                   redirect_url:,
                   action_name: action.display_name || action.name.humanize,
                   execution_mode:)
      end
    end
  end
end

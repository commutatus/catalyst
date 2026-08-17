module CmAdmin
  module Actions
    class CustomMethod < Base
      Result = Struct.new(:ar_object, :performed, keyword_init: true)

      def call
        records = controller.send(:fetch_records_for_show_or_associated_action)
        ar_object = if action.parent == 'index'
                      controller.send(:setup_filtered_records, params, records)
                    else
                      controller.send(:resource_identifier)
                      controller.instance_variable_get(:@ar_object)
                    end
        controller.instance_variable_set(:@ar_object, ar_object) if ar_object
        Result.new(ar_object:, performed: controller.performed?)
      end
    end
  end
end

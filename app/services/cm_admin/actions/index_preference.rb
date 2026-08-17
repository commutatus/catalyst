module CmAdmin
  module Actions
    class IndexPreference < Base
      Result = Struct.new(:preference, :success, keyword_init: true)
      ResetResult = Struct.new(:ar_model_name, :success, keyword_init: true)

      def call
        save
      end

      def save
        preference = find_or_initialize_preference
        preference.visible_columns = params[:cm_index_preference][:visible_columns] if params.dig(:cm_index_preference, :visible_columns).present?
        preference.hidden_columns = params[:cm_index_preference][:hidden_columns] if params.dig(:cm_index_preference, :hidden_columns).present?
        if preference.hidden_columns.present? && preference.visible_columns.present?
          preference.hidden_columns = preference.hidden_columns - preference.visible_columns
        end
        preference.records_per_page = params[:cm_index_preference][:per_page].to_i if params.dig(:cm_index_preference, :per_page).present?

        Result.new(preference:, success: preference.save!)
      end

      def reset
        preference_params = params[:cm_index_preference]
        ar_model_name = preference_params[:associated_ar_model_name].presence || preference_params[:ar_model_name]
        associated_ar_model_name = preference_params[:associated_ar_model_name].present? ? preference_params[:ar_model_name] : nil
        preference = CmIndexPreference.find_by(
          user_id: Current.user.id,
          ar_model_name: ar_model_name,
          associated_ar_model_name: associated_ar_model_name
        )
        ResetResult.new(ar_model_name: ar_model_name, success: preference&.destroy.present?)
      end

      private

      def find_or_initialize_preference
        preference_params = params[:cm_index_preference]
        if preference_params[:associated_ar_model_name].present?
          CmIndexPreference.where(user_id: Current.user.id,
                                  ar_model_name: preference_params[:associated_ar_model_name].presence,
                                  associated_ar_model_name: preference_params[:ar_model_name]).first_or_initialize
        else
          CmIndexPreference.where(user_id: Current.user.id,
                                  ar_model_name: preference_params[:ar_model_name],
                                  associated_ar_model_name: nil).first_or_initialize
        end
      end
    end
  end
end

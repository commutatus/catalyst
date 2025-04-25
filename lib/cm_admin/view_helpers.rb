module CmAdmin
  module ViewHelpers
    Dir[File.expand_path('view_helpers', __dir__) + '/*.rb'].each { |f| require f }

    include ActionDropdownHelper
    include FieldDisplayHelper
    include FilterHelper
    include FormHelper
    include ManageColumnPopupHelper
    include NavigationHelper
    include PageInfoHelper

    # Included Rails view helper
    include ActionView::Helpers::FormTagHelper
    include ActionView::Helpers::TagHelper
    include ActionView::Helpers::NumberHelper

    def humanized_ar_collection_count(count, model_name)
      table_name = count == 1 ? model_name.singularize : model_name.pluralize
      "#{number_with_delimiter(count.to_i)} #{table_name.humanize.downcase} found"
    end

    def toast_message(message, toast_type)
      tag.div class: 'cm-toast-container' do
        tag.div class: "toast #{toast_type == 'alert' ? 'text-white bg-danger' : ''}", role: 'alert', 'aria-live': 'assertive', 'aria-atomic': 'true', data: { behaviour: 'toast' } do
          tag.div class: 'd-flex' do
            concat tag.div message.html_safe, class: 'toast-body'
            concat tag.button '', type: 'button', class: "btn-close me-2 m-auto #{toast_type == 'alert' ? 'btn-close-white' : ''}", data: { 'bs-dismiss': 'toast' }, 'aria-label': 'Close'
          end
        end
      end
    end

    def project_name_with_env
      return CmAdmin.config.project_name if Rails.env.production?

      env = if Rails.env.development?
              'DEV'
            elsif Rails.env.staging?
              'STG'
            else
              Rails.env
            end
      "[#{env}] #{CmAdmin.config.project_name}"
    end
  end
end

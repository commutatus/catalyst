module CmAdmin
  module ViewHelpers
    class AutoSaveFormBuilder < ::ActionView::Helpers::FormBuilder
      %i[text_field text_area email_field number_field password_field select].each do |method_name|
        define_method(method_name) do |attribute, options = {}|
          options[:data] ||= {}

          # Convert nested form names like "post[comments_attributes][0]" => "post.comments[]."
          model_prefix = object_name.to_s.gsub(/\]\[|\[|\]/, '.').gsub(/\.$/, '')
          options[:data][:model] ||= model_prefix
          options[:data][:attribute] ||= attribute

          super(attribute, options = {})
        end
      end
    end
  end
end

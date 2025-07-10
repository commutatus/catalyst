require_relative 'utils/associations'

module CmAdmin
  module Models
    class Column
      include Utils::Associations

      attr_accessor :field_name, :field_type, :header, :format, :prefix, :suffix, :exportable, :round, :height, :width,
                    :cm_css_class, :link, :url, :custom_method, :helper_method, :managable, :lockable, :drawer_partial, :tag_class,
                    :display_if, :association_name, :association_type, :viewable, :link_text, :export_method

      def initialize(field_name, attributes = {})
        @field_name = field_name
        set_default_values
        attributes.each do |key, value|
          send("#{key}=", value)
        end

        # formatting header (either field_name or value present in header attribute)
        send("header=", format_header)
        self.height = 50 if field_type == :image && height.nil?
        self.width = 50 if field_type == :image && width.nil?
        self.display_if = ->(arg) { true } if display_if.nil?
        self.export_method = self.field_name if export_method.nil?

        validation_for_association
      end

      # returns a string value as a header (either field_name or value present in header attribute)
      def format_header
        header_value = if header.present?
                         header.to_s
                       elsif field_type.to_s == 'association'
                         association_name.to_s.titleize
                       else
                         field_name.to_s.titleize
                       end
        header_value
      end

      def set_default_values
        self.exportable = true
        self.managable = true
        self.lockable = false
        self.viewable = true
        self.tag_class = {}
        self.field_type = :string
      end

      class << self
        def find_by(model, action_name, search_hash)
          model.available_fields[action_name].find { |column| column.field_name == search_hash[:name] }
        end
      end
    end
  end
end

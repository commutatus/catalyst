module Catalyst
  module Models
    module DynamicOption
      module_function

      def validate!(option)
        return option if option.nil? || option == true || option == false || option.is_a?(Proc)

        raise ArgumentError, "dynamic: expects true, false or a proc, got #{option.inspect}"
      end

      def enabled?(option, record, associated_record)
        option.is_a?(Proc) ? option.call(record, associated_record) : option.present?
      end
    end
  end
end

module CmAdmin
  module Actions
    class ResetSortColumns < Base
      def call
        model.default_sort_column = nil
        model.default_sort_direction = nil
        model.default_sort_datatype = 'STRING'
      end
    end
  end
end

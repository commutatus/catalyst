module Catalyst
  module Models
    class Export
      class << self
        def exportable_columns(klass, action_name: :index)
          klass.available_fields[action_name].select(&:exportable)
        end
      end
    end
  end
end

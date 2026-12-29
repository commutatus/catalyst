module Catalyst
  module CustomHelper
    def select_options_for_ct_role(_record = nil, _field_name = nil)
      Catalyst::Role.order(:name).pluck(:name, :id)
    end
  end
end

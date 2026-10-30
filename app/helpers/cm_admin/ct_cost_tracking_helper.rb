module CmAdmin
  module CtCostTrackingHelper
    def ct_cost_tracking_model_options
      ::CtCostTracking.distinct.pluck(:model).compact.map { |m| [m, m] }
    end

    def ct_cost_tracking_provider_options
      ::CtCostTracking.distinct.pluck(:provider).compact.map { |p| [p, p] }
    end
  end
end

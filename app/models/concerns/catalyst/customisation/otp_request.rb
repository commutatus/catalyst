module Catalyst
  module Customisation::OtpRequest
    extend ActiveSupport::Concern

    # Override in host app to run custom logic after this OTP request is verified.
    def after_verified
    end
  end
end

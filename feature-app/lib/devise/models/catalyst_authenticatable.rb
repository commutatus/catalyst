require Rails.root.join("lib/devise/strategies/catalyst_authenticatable")

module Devise
  module Models
    module CatalystAuthenticatable
      extend ActiveSupport::Concern
    end
  end
end

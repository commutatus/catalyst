module Catalyst
  module UI
    module Toast
      class Component < Catalyst::ApplicationComponent
        TYPES = %i[success danger warning info].freeze
        FLASH_TYPES = {notice: :info, success: :success, alert: :danger, error: :danger}.freeze

        def initialize(message:, type: :info, icon: nil, behaviour: "toast", autohide: true)
          @message = message
          @icon = icon
          @autohide = autohide
          @type = validate_inclusion!(:type, FLASH_TYPES.fetch(type.to_sym, type.to_sym), TYPES)
          @behaviour = behaviour
        end

        def data_attributes
          {behaviour: @behaviour, controller: "toast", "bs-autohide": (@autohide ? nil : "false")}.compact
        end

        def live_region_attributes
          if @type == :danger
            {role: "alert", "aria-live": "assertive"}
          else
            {role: "status", "aria-live": "polite"}
          end
        end
      end
    end
  end
end

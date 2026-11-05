module CmAdmin
  # Airbrake has no Rails.error integration, so apps still on Errbit/Airbrake
  # would otherwise stop receiving cm-admin errors. Only cm-admin's own reports
  # are forwarded: Rails also reports unhandled request and job errors through
  # Rails.error, and Airbrake already captures those itself.
  class AirbrakeErrorSubscriber
    SOURCE = "cm_admin"

    def self.register!
      Rails.error.unsubscribe(self)
      Rails.error.subscribe(new)
    end

    def self.register_if_airbrake_loaded!
      register! if defined?(::Airbrake)
    end

    def report(error, handled:, severity:, context:, source: nil, **)
      return unless source == SOURCE

      ::Airbrake.notify(error, context)
    end
  end
end

module Catalyst
  # Wraps the host's Zeitwerk inflector so cm_admin/ui loads as Catalyst::UI. A global "ui" => "UI" rule
  # would also rename host apps' own ui folders (Ui:: to UI::), so the rule only matches a ui folder
  # directly inside a cm_admin folder: the engine's components, the feature app's previews, and any
  # host components added to that namespace.
  class ComponentsInflector
    def initialize(inflector)
      @inflector = inflector
    end

    def camelize(basename, abspath)
      return "UI" if basename == "ui" && File.basename(File.dirname(abspath)) == "cm_admin"

      @inflector.camelize(basename, abspath)
    end

    def inflect(overrides)
      @inflector.inflect(overrides)
    end

    def method_missing(name, ...)
      @inflector.respond_to?(name) ? @inflector.public_send(name, ...) : super
    end

    def respond_to_missing?(name, include_private = false)
      @inflector.respond_to?(name, include_private) || super
    end
  end
end

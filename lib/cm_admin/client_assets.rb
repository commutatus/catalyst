module CmAdmin
  # The host app's own custom.css and custom.js, loaded on every admin page. Apps set up before the
  # Catalyst rename keep them in cm_admin/, so that folder stays supported as a fallback.
  module ClientAssets
    DIRECTORIES = %w[catalyst cm_admin].freeze

    module_function

    def directory(kind, root: Rails.root)
      DIRECTORIES.find { |dir| root.join("app/assets", kind.to_s, dir).glob("custom.*").any? } || DIRECTORIES.last
    end

    def logical_path(kind, root: Rails.root)
      "#{directory(kind, root:)}/custom"
    end

    def precompile_paths(root: Rails.root)
      ["#{logical_path(:stylesheets, root:)}.css", "#{logical_path(:javascripts, root:)}.js"]
    end
  end
end

module CmAdmin
  module UI
    module Toast
      class ComponentPreview < ViewComponent::Preview
        # Toasts start hidden until Bootstrap shows them, so previews add the `show` class.
        #
        # @param title text
        # @param body textarea
        # @param type select { choices: [info, success, warning, danger] }
        # @param link text
        def playground(title: "Users export is ready", body: "1,204 rows exported.", type: :success, link: "/cm_admin")
          render Component.new(title:, body:, type: type.to_sym, link:, autohide: false, class: "show")
        end

        def info
          render Component.new(title: "Maintenance tonight at 10 PM", autohide: false, class: "show")
        end

        def warning
          render Component.new(title: "Users import completed with errors", type: :warning, link: "/cm_admin",
            link_text: "View import", autohide: false, class: "show")
        end

        def danger
          render Component.new(title: "Users import failed", body: "The file has no header row.", type: :danger,
            autohide: false, class: "show")
        end
      end
    end
  end
end

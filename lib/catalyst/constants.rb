module Catalyst
  DEFAULT_ACTIONS = {
    index: {
      verb: :get,
      path: "/"
    },
    new: {
      verb: :get,
      path: "new"
    },
    show: {
      verb: :get,
      path: ":id"
    },
    create: {
      verb: :post,
      path: "/"
    },
    edit: {
      verb: :get,
      path: ":id/edit"
    },
    update: {
      verb: :patch,
      path: ":id"
    },
    destroy: {
      verb: :delete,
      path: ":id"
    },
    history: {
      verb: :get,
      path: ":id/history"
    },
    custom_action: {
      verb: :post
    },
    export: {
      verb: :post,
      path: "export_to_file"
    },
    mentions: {
      verb: :get,
      path: "mentions"
    },
    rich_text_templates: {
      verb: :get,
      path: "rich_text_templates"
    }
  }.freeze
  REJECTABLE_FIELDS = %w[id created_at updated_at].freeze
  NO_ACCESS = "No Access".freeze
  FILE_NOT_AVAILABLE_IMAGE_PATH = "/assets/image_not_available.svg".freeze
  PREVIEW_NOT_AVAILABLE_IMAGE_PATH = "/assets/preview_unavailable.svg".freeze
end

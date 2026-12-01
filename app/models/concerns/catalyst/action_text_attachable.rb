module Catalyst::ActionTextAttachable
  extend ActiveSupport::Concern

  included do
    include ActionText::Attachable

    def content_type
      "application/vnd.actiontext.mention"
    end

    def to_attachable_partial_path
      "catalyst/main/mentioned"
    end
  end
end

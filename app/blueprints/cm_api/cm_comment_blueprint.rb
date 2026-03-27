module Blueprints
  module CmApi
    class CmCommentBlueprint < Blueprinter::Base
      fields :id, :content, :created_by_name, :created_by_email, :created_at, :updated_at
    end
  end
end

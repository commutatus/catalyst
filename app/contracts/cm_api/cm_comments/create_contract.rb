module Contracts
  module CmApi
    module CmComments
      class CreateContract < Dry::Validation::Contract
        params do
          required(:content).filled(:string)
          required(:created_by_name).filled(:string)
          required(:created_by_email).filled(:string)
          required(:project_key).filled(:string)
          required(:cm_support_ticket_id).filled(:integer)
        end

        # rule(:project_key).validate(:validate_project_key)
        # rule(:cm_support_ticket_id).validate(:validate_support_ticket)
      end
    end
  end
end

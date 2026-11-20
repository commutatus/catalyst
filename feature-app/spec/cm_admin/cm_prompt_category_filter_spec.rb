require "rails_helper"

RSpec.describe "CmPrompt category filter", type: :request do
  include Warden::Test::Helpers

  let(:estimation) { FactoryBot.create(:constant, constant_type: "cm_prompt_category", name: "Estimation") }
  let(:proposal) { FactoryBot.create(:constant, constant_type: "cm_prompt_category", name: "Proposal") }
  let!(:estimation_prompt) { CmPrompt.create!(name: "Estimate a feature", category_ids: [estimation.id]) }
  let!(:proposal_prompt) { CmPrompt.create!(name: "Draft a proposal", category_ids: [proposal.id]) }
  let!(:uncategorised_prompt) { CmPrompt.create!(name: "Summarise a call") }

  describe ".category_filter" do
    it "keeps prompts in any of the given categories" do
      expect(CmPrompt.category_filter([estimation.id.to_s])).to contain_exactly(estimation_prompt)
      expect(CmPrompt.category_filter([estimation.id, proposal.id])).to contain_exactly(estimation_prompt, proposal_prompt)
    end

    it "supports the advanced filter operators" do
      expect(CmPrompt.category_filter([estimation.id], "is_not")).to contain_exactly(proposal_prompt, uncategorised_prompt)
      expect(CmPrompt.category_filter(nil, "is_empty")).to contain_exactly(uncategorised_prompt)
      expect(CmPrompt.category_filter(nil, "is_not_empty")).to contain_exactly(estimation_prompt, proposal_prompt)
    end
  end

  describe "GET /cm_admin/cm_prompts" do
    before do
      cm_role = FactoryBot.create(:cm_role)
      cm_role.update_permissions("CmPrompt" => {"index" => {"is_checked" => "1", "scope_name" => "all"}})
      cm_role.cm_permissions.reset
      login_as(FactoryBot.create(:user, cm_role:), scope: :user)
    end

    it "lists only the prompts in the selected category" do
      filters = CmAdmin::Utils.encode_filter_params({multi_select: {category_ids: [estimation.id.to_s]}})

      get "/cm_admin/cm_prompts", params: {filters:}

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Estimate a feature")
      expect(response.body).not_to include("Draft a proposal", "Summarise a call")
    end

    it "labels the category filter Category" do
      get "/cm_admin/cm_prompts"

      expect(response.body).to include("Select/search category")
      expect(response.body).not_to include("Category Ids", "category ids")
    end
  end
end

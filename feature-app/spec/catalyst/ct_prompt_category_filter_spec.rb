require "rails_helper"

RSpec.describe "Catalyst::Prompt category filter", type: :request do
  let(:estimation) { FactoryBot.create(:constant, constant_type: "ct_prompt_category", name: "Estimation") }
  let(:proposal) { FactoryBot.create(:constant, constant_type: "ct_prompt_category", name: "Proposal") }
  let!(:estimation_prompt) { Catalyst::Prompt.create!(name: "Estimate a feature", category_ids: [estimation.id]) }
  let!(:proposal_prompt) { Catalyst::Prompt.create!(name: "Draft a proposal", category_ids: [proposal.id]) }
  let!(:uncategorised_prompt) { Catalyst::Prompt.create!(name: "Summarise a call") }

  describe ".category_filter" do
    it "keeps prompts in any of the given categories" do
      expect(Catalyst::Prompt.category_filter([estimation.id.to_s])).to contain_exactly(estimation_prompt)
      expect(Catalyst::Prompt.category_filter([estimation.id, proposal.id])).to contain_exactly(estimation_prompt, proposal_prompt)
    end

    it "supports the advanced filter operators" do
      expect(Catalyst::Prompt.category_filter([estimation.id], "is_not")).to contain_exactly(proposal_prompt, uncategorised_prompt)
      expect(Catalyst::Prompt.category_filter(nil, "is_empty")).to contain_exactly(uncategorised_prompt)
      expect(Catalyst::Prompt.category_filter(nil, "is_not_empty")).to contain_exactly(estimation_prompt, proposal_prompt)
    end
  end

  describe "GET /catalyst/ct_prompts" do
    before { catalyst_sign_in(role: catalyst_role(Catalyst::Prompt => %i[index])) }

    it "lists only the prompts in the selected category" do
      index = catalyst_index(Catalyst::Prompt, filters: {category_ids: [estimation]})

      expect(index).to list_records(estimation_prompt)
    end

    it "labels the category filter Category" do
      get catalyst_path(Catalyst::Prompt, :index)

      expect(response.body).to include("Select/search category")
      expect(response.body).not_to include("Category Ids", "category ids")
    end
  end
end

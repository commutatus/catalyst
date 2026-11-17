require "rails_helper"

RSpec.describe CmAdmin::Actions::ProgressiveForms::Clear do
  let(:user) { FactoryBot.create(:user) }

  before { Current.user = user }
  after { Current.reset }

  def call(params)
    described_class.new(action: nil, ar_model: nil, params: ActionController::Parameters.new(params), controller: nil).call
  end

  it "destroys only the current user's draft for the form" do
    allow(CtFormDraft).to receive(:find_by).and_call_original

    draft = FactoryBot.create(:ct_form_draft, owner: user, form_id: "form-1")
    other = FactoryBot.create(:ct_form_draft, form_id: "other-form")

    result = call(form_id: "form-1")

    expect(result.head).to eq(:ok)
    expect(CtFormDraft).to have_received(:find_by).with(form_id: "form-1", owner: user)
    expect(CtFormDraft.exists?(draft.id)).to be false
    expect(CtFormDraft.exists?(other.id)).to be true
  end

  it "returns ok when form_id is blank" do
    expect(call({}).head).to eq(:ok)
  end
end

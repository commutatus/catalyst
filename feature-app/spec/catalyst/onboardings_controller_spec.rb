require "rails_helper"

RSpec.describe "Onboarding progress endpoints", type: :request do
  let(:user) { catalyst_sign_in }

  before { user }

  def progress = Catalyst::OnboardingProgress.find_by(owner: user, key: "demo_forms")

  it "records each event, keeping the first time of each" do
    Catalyst::OnboardingProgress.create!(owner: user, key: "demo_forms", announced_at: 2.days.ago)

    %w[announce dismiss complete].each do |event|
      catalyst_request(:post, "/catalyst/onboardings/demo_forms/#{event}")
      expect(response).to have_http_status(:no_content)
    end

    expect(progress.announced_at.to_i).to eq(2.days.ago.to_i)
    expect(progress.dismissed_at).to be_present
    expect(progress.completed_at).to be_present
  end

  it "rejects unknown onboarding keys" do
    catalyst_request(:post, "/catalyst/onboardings/nope/announce")

    expect(response).to have_http_status(:not_found)
    expect(Catalyst::OnboardingProgress.where(key: "nope")).to be_empty
  end

  context "when signed out" do
    let(:user) { nil }

    it "records nothing" do
      expect { post "/catalyst/onboardings/demo_forms/announce" }.not_to change(Catalyst::OnboardingProgress, :count)
    end
  end
end

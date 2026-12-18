require "rails_helper"

RSpec.describe Catalyst::WebhooksController, type: :controller do
  controller(described_class) do
    private

    def process_webhook = raise("processed an unauthenticated webhook")
  end

  before { routes.draw { post "receive" => "catalyst/webhooks#receive" } }

  it "rejects the request when the subclass doesn't authenticate it" do
    post :receive

    expect(response).to have_http_status(:unauthorized)
  end
end

require "rails_helper"

RSpec.describe "Global search results", type: :request do
  let(:model) { Catalyst::Model.find_by(name: "DemoForm") }

  before do
    allow(Catalyst.config).to receive(:global_search_models).and_return([DemoForm])
    allow(model).to receive(:global_search_fields).and_return(%i[name status])
    FactoryBot.create(:demo_form, :published, name: "zzqq<img src=x onerror=alert(document.domain)>")
    catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show]))

    get "/catalyst/global_search", params: {q: "zzqq"}, headers: {"Accept" => "text/vnd.turbo-stream.html"}
  end

  it "escapes text from the record" do
    expect(response.body).to include("zzqq&lt;img src=x")
    expect(response.body).not_to include("<img")
  end

  it "still renders field markup such as badges" do
    expect(response.body).to match(/<span[^>]*class="[^"]*badge[^"]*"[^>]*>\s*PUBLISHED/)
  end
end

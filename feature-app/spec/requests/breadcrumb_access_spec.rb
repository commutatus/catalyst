require "rails_helper"

RSpec.describe "Breadcrumbs from the URL", type: :request do
  let(:demo_form) { FactoryBot.create(:demo_form) }
  let(:post_record) { FactoryBot.create(:blog_post, title: "Unreleased Figures") }

  def breadcrumbs(model: "blog_post", id: post_record.id)
    get "/catalyst/demo_forms/#{demo_form.id}", params: {ct_bc: {"0" => {model:, id:}}}
    expect(response).to have_http_status(:ok)
    response.body
  end

  it "shows the title of a record the user can view" do
    catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show], BlogPost => %i[index show]))

    expect(breadcrumbs).to include("Unreleased Figures")
  end

  it "shows only the ID when the role can't view the model" do
    catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show]))

    body = breadcrumbs

    expect(body).not_to include("Unreleased Figures")
    expect(body).to include("#{post_record.id} /")
  end

  it "shows only the ID when the record is outside the role's scope" do
    catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show], BlogPost => %i[index show]))
    allow(Catalyst::Authorization).to receive(:policy_scope).and_call_original
    allow(Catalyst::Authorization).to receive(:policy_scope).with("BlogPost", :show, missing: :none).and_return(BlogPost.none)

    expect(breadcrumbs).not_to include("Unreleased Figures")
  end
end

require "rails_helper"

RSpec.describe "Return path after a form", type: :request do
  let(:owner) { FactoryBot.create(:user) }
  let(:category) { FactoryBot.create(:blog_category) }
  let!(:demo_form) { FactoryBot.create(:demo_form, user: owner) }

  before { catalyst_sign_in(role: catalyst_role(DemoForm => %i[index show new edit activate], BlogCategory => %i[index show new edit])) }

  def update_form(headers: {}, **params)
    patch "/catalyst/blog_categories/#{category.id}", params: {blog_category: {name: "Updated"}, **params}, headers:
  end

  hostile = {
    "a script URL" => "javascript:alert(1)",
    "another site" => "https://evil.example/fake-login",
    "a protocol-relative URL" => "//evil.example",
    "a backslash URL" => "/\\evil.example",
    "a URL with a tab" => "/\t/evil.example",
    "a same-host URL with a double slash path" => "http://www.example.com//evil.example"
  }

  hostile.each do |description, referrer|
    it "ignores #{description}" do
      get "/catalyst/demo_forms/new", params: {referrer:}
      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).css("input[name=referrer]")).to be_empty

      update_form(referrer:)
      expect(category.reload.name).to eq("Updated")
      expect(response).to redirect_to("/catalyst/blog_categories/#{category.id}")
    end
  end

  it "doesn't pass a hostile referrer on through the form's action URL" do
    get "/catalyst/demo_forms/new", params: {referrer: "https://evil.example", associated_class: "user", associated_id: owner.id}

    expect(Nokogiri::HTML(response.body).css("form[action*='evil.example']")).to be_empty
  end

  it "ignores a referrer that is not a string" do
    update_form(referrer: {a: "b"})

    expect(response).to redirect_to("/catalyst/blog_categories/#{category.id}")
  end

  ["/catalyst/demo_forms?page=2&status[]=draft", "http://www.example.com/catalyst/demo_forms?page=2&status[]=draft"].each do |referrer|
    it "keeps the in-app referrer #{referrer}" do
      get "/catalyst/demo_forms/new", params: {referrer:}
      expect(Nokogiri::HTML(response.body).at_css("input[name=referrer]")["value"]).to eq("/catalyst/demo_forms?page=2&status[]=draft")

      update_form(referrer:)
      expect(response).to redirect_to("/catalyst/demo_forms?page=2&status[]=draft")
    end
  end

  it "returns to the form after save and continue, but not to another site" do
    update_form(commit_action: "save_and_continue", headers: {"Referer" => "http://www.example.com/catalyst/blog_categories/#{category.id}/edit"})
    expect(response).to redirect_to("/catalyst/blog_categories/#{category.id}/edit")

    update_form(commit_action: "save_and_continue", headers: {"Referer" => "https://evil.example/"})
    expect(response).to redirect_to("/catalyst/blog_categories/#{category.id}")
  end

  it "applies the same rules to a multi-step form" do
    last_step = Catalyst::Model.find_by(name: "DemoForm").find_action("edit").steps.size - 1

    {"https://evil.example" => "/catalyst/demo_forms/#{demo_form.id}", "/catalyst/users" => "/catalyst/users"}.each do |referrer, destination|
      patch "/catalyst/demo_forms/#{demo_form.id}", params: {demo_form: {name: "Updated"}, step: last_step, referrer:}
      expect(response).to redirect_to(destination)
    end
  end

  it "still follows an outside redirect_to set in the model's configuration" do
    edit_action = Catalyst::Model.find_by(name: "BlogCategory").find_action("edit")
    allow(edit_action).to receive(:redirect_to).and_return(->(_record) { "https://partner.example/done" })

    update_form

    expect(response).to redirect_to("https://partner.example/done")
  end

  describe "custom actions" do
    let(:action) { Catalyst::Model.find_by(name: "DemoForm").find_action("activate") }

    before { demo_form.update!(is_active: false) }

    def activate(referer) = post("/catalyst/demo_forms/#{demo_form.id}/activate", headers: {"Referer" => referer})

    it "return to the in-app page they ran from" do
      activate("http://www.example.com/catalyst/demo_forms?page=2")

      expect(response).to redirect_to("/catalyst/demo_forms?page=2#row-#{demo_form.id}")
    end

    it "don't return to another site" do
      activate("https://evil.example/")

      expect(response).to redirect_to("/catalyst/demo_forms/#{demo_form.id}#row-#{demo_form.id}")
    end

    it "still follow an outside redirection_url set in the model's configuration" do
      allow(action).to receive(:redirection_url).and_return("https://partner.example/done")
      activate("http://www.example.com/catalyst/demo_forms")

      expect(response).to redirect_to("https://partner.example/done#row-#{demo_form.id}")
    end
  end
end

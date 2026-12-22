require "rails_helper"

RSpec.describe "Catalyst::Prompt slugs", type: :helper do
  let(:prompt) { Catalyst::Prompt.create!(name: "Project estimate", prompt: "<p>Hi <strong>you</strong></p>") }

  it "parameterizes a typed slug" do
    prompt.update!(slug: %(My Prompt"><img src=x>))

    expect(prompt.slug).to eq("my-prompt-img-src-x")
  end

  it "rejects a slug with no usable characters" do
    expect(prompt.update(slug: "!!!")).to be(false)
    expect(prompt.errors).to include(:slug)
  end

  it "takes the slug from the name when blank" do
    expect(prompt.slug).to eq("project-estimate")
  end

  it "leaves an existing slug alone until it is edited" do
    prompt.update_column(:slug, "Old Slug")
    prompt.update!(name: "Renamed")

    expect(prompt.reload.slug).to eq("Old Slug")
  end

  it "escapes an unsafe slug saved before slugs were parameterized" do
    slug = %(x"><img src="x" onerror="alert(1)">)
    prompt.update_column(:slug, slug)
    helper.extend(Catalyst::ViewHelpers)
    helper.instance_variable_set(:@model, Catalyst::Model.find_by(name: "DemoForm"))
    allow(Catalyst::Authorization).to receive(:policy_scope).and_return(Catalyst::Prompt.where(id: prompt.id))

    fragment = Nokogiri::HTML5.fragment(helper.send(:build_lexxy_prompt))
    item = fragment.at_css("lexxy-prompt[trigger='/'][name='template'][insert-editable-text] > lexxy-prompt-item")

    expect(item.to_h).to eq("search" => slug, "data-template-id" => prompt.id.to_s, "data-template-slug" => slug)
    expect(item.at_css("template[type='menu']").inner_html).to include("&lt;img")
    expect(item.at_css("template[type='editor']").inner_html).to include("<strong>you</strong>")
    expect(fragment.css("img")).to be_empty
  end
end

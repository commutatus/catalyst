require "rails_helper"

RSpec.describe "Vendored pagy JavaScript" do
  it "is the script of the installed pagy gem" do
    vendored = Catalyst::Engine.root.join("vendor/javascript/pagy.js")

    expect(vendored.read).to eq(Pagy::ROOT.join("javascripts/pagy.mjs").read)
  end
end

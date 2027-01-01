require "rails_helper"

RSpec.describe "Catalyst importmap" do
  let(:pins) { JSON.parse(Rails.application.importmap.to_json(resolver: ActionController::Base.helpers))["imports"].keys }
  let(:scripts) { Catalyst::Engine.root.glob("app/assets/javascripts/catalyst/**/*.js") }

  it "pins every module Catalyst's scripts import" do
    imports = scripts.flat_map do |script|
      script.read.scan(/^\s*(?:import|export)\b[^;]*?from\s+["']([^"']+)["']|^\s*import\s+["']([^"']+)["']|\bimport\(\s*["']([^"']+)["']/)
        .flatten.compact.map { |name| [script.basename.to_s, name] }
    end

    expect(imports).to include(["sidebar_controller.js", "catalyst/constants/global"])
    expect(imports.reject { |_script, name| pins.include?(name) }).to be_empty
  end
end

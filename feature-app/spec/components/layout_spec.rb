require "rails_helper"

RSpec.describe "Component layout" do
  root = Catalyst::Engine.root.join("app/components/cm_admin")

  it "keeps each component in its own folder as component.rb" do
    misplaced = Dir[root.join("**/*.rb")].reject do |path|
      File.basename(path) == "component.rb" || path == root.join("application_component.rb").to_s
    end

    expect(misplaced).to be_empty, "Move these to <name>/component.rb: #{misplaced.join(", ")}"
  end

  it "keeps each template next to its class as component.html.slim" do
    misplaced = Dir[root.join("**/*.{slim,erb,haml}")].reject do |path|
      File.basename(path) == "component.html.slim" && File.exist?(File.join(File.dirname(path), "component.rb"))
    end

    expect(misplaced).to be_empty, "Rename these to component.html.slim next to component.rb: #{misplaced.join(", ")}"
  end
end

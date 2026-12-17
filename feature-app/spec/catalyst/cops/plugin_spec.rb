require "spec_helper"
require "catalyst/cops/cops_helper"

RSpec.describe RuboCop::Cop::Catalyst::Plugin do
  let(:context) { LintRoller::Context.new(engine: :rubocop) }

  it "points at the default config when no options are given" do
    rules = described_class.new({}).rules(context)

    expect(rules.type).to eq(:path)
    expect(rules.value).to eq(described_class::DEFAULT_CONFIG)
  end

  it "passes title_case_acronyms to the TitleCase cop" do
    rules = described_class.new("title_case_acronyms" => %w[DRE]).rules(context)

    expect(rules.type).to eq(:object)
    expect(rules.value.dig("Catalyst/TitleCase", "Acronyms")).to eq(%w[DRE])
    expect(rules.value).to include("Catalyst/FieldType")
  end
end

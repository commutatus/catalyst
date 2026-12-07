require "rails_helper"

RSpec.describe Catalyst::Workflows::Definition do
  include WorkflowHelpers

  def errors_for(definition) = described_class.new(definition).errors

  it "accepts a query followed by a delivery" do
    expect(errors_for(report_definition)).to be_empty
  end

  it "rejects a target that is not a Catalyst model" do
    expect(errors_for(report_definition(target_model: "Kernel"))).to eq(['target_model "Kernel" is not a Catalyst model'])
  end

  it "rejects unknown top-level keys" do
    expect(errors_for(report_definition.merge("command" => "rm -rf /"))).to include(/unknown keys command/)
  end

  it "requires the first step to be a query and a deliver step somewhere" do
    expect(errors_for(report_definition(steps: [{"kind" => "deliver"}]))).to eq(["the first step must be a query"])
    expect(errors_for(report_definition(steps: [{"kind" => "query"}]))).to eq(["needs at least one deliver step"])
  end

  it "rejects unknown step kinds" do
    errors = errors_for(report_definition(steps: [{"kind" => "query"}, {"kind" => "shell"}, {"kind" => "deliver"}]))

    expect(errors.first).to include('unknown step kinds "shell"')
  end

  it "rejects filters, columns and sorts the index page does not define" do
    steps = [
      {"kind" => "query", "filters" => {"password" => "x"}, "columns" => ["secret"], "sort_column" => "secret"},
      {"kind" => "deliver"}
    ]

    expect(errors_for(report_definition(steps:))).to include(
      a_string_matching(/password is not an index filter of DemoForm/),
      a_string_matching(/secret is not an index column/),
      a_string_matching(/sort_column must be one of/)
    )
  end

  it "only allows relative date presets on date filters" do
    steps = [{"kind" => "query", "relative_dates" => {"status" => "last_week", "created_at" => "next_year"}}, {"kind" => "deliver"}]

    expect(errors_for(report_definition(steps:))).to include(
      a_string_matching(/status is not a date filter/),
      a_string_matching(/created_at must be one of today/)
    )
  end

  it "rejects unknown settings on a step" do
    steps = [{"kind" => "query"}, {"kind" => "deliver", "to" => "someone@example.com"}]

    expect(errors_for(report_definition(steps:))).to include(a_string_matching(/step 2 \(deliver\): unknown settings to/))
  end

  it "requires a value for count conditions" do
    steps = [{"kind" => "query"}, {"kind" => "condition", "when" => "count_at_least"}, {"kind" => "deliver"}]

    expect(errors_for(report_definition(steps:))).to include(a_string_matching(/value must be a whole number/))
  end
end

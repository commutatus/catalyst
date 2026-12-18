require "rails_helper"

RSpec.describe Catalyst::BotPresentation do
  let(:model) { Catalyst::Mcp::Registry.find_model!("demo_form") }
  let(:nested_field) do
    Catalyst::Models::NestedField.new("constant_maps").tap do |nested|
      nested.fields << Catalyst::Models::Field.new(:name, label: "Name")
      nested.fields << Catalyst::Models::Field.new(:status,
        field_type: :badge, badge_class: {"In Progress": "ct-badge-yellow", "Not Requested": "ct-badge-red"})
    end
  end

  after { Current.reset }

  it "provides the configured badge token without changing the raw tool value" do
    result = described_class.tool_result({"status" => "draft"}, model)

    expect(result["status"]).to eq("draft")
    expect(result.dig("display_values", "status")).to eq("[[badge:demo_form:status:draft]]")
  end

  it "provides local timestamps with AM/PM using the user's time zone" do
    Current.user = double(time_zone: "Asia/Kolkata", timezone: nil)
    field = Catalyst::Models::Field.new(:created_at, field_type: :datetime, format: "%d %b, %Y %I:%M %p")
    allow(Catalyst::Mcp::ToolSchema).to receive(:action_fields).with(model, :index).and_return([field])
    allow(Catalyst::Mcp::ToolSchema).to receive(:action_fields).with(model, :show).and_return([])

    result = described_class.tool_result({"data" => [{"created_at" => "2026-12-09T12:30:00Z"}]}, model)

    expect(result.dig("data", 0, "display_values", "created_at")).to eq("09 Dec, 2026 06:00 PM")
    expect(result.dig("data", 0, "created_at")).to eq("2026-12-09T12:30:00Z")
  end

  it "supplies a browser-local datetime token when no user time zone is stored" do
    result = described_class.tool_result({"created_at" => "2026-12-09T12:30:00Z"}, model)

    expect(result.dig("display_values", "created_at")).to match(/\A\[\[datetime:demo_form:created_at:/)
  end

  it "adds display values to the tool text actually sent to the model" do
    transport = Catalyst::BotMcp::Transport.new
    response = {"result" => {"content" => [{"type" => "text", "text" => {"status" => "draft"}.to_json}]}}
    server = double(handle_json: response.to_json)
    allow(transport).to receive(:server).and_return(server)

    result = transport.request({method: "tools/call", params: {name: "demo_form_list"}})
    content = RubyLLM::MCP::Result.new(result["result"]).content

    expect(JSON.parse(content).dig("display_values", "status")).to eq("[[badge:demo_form:status:draft]]")
  end

  it "keeps the original tool output when presentation transformation fails" do
    transport = Catalyst::BotMcp::Transport.new
    response = {"result" => {"content" => [{"type" => "text", "text" => {"status" => "draft"}.to_json}]}}
    server = double(handle_json: response.to_json)
    allow(transport).to receive(:server).and_return(server)
    allow(described_class).to receive(:tool_result).and_raise(StandardError, "broken presentation")

    result = transport.request({method: "tools/call", params: {name: "demo_form_list"}})
    content = RubyLLM::MCP::Result.new(result["result"]).content

    expect(JSON.parse(content)).to eq("status" => "draft")
  end

  it "uses the platform time zone when the user has no preference" do
    Time.use_zone("America/New_York") do
      expect(described_class.zone.name).to eq("America/New_York")
    end
  end

  it "renders badge tokens with the same class and label as the index" do
    fragment = Nokogiri::HTML.fragment("<table><tr><td>[[badge:demo_form:status:draft]]</td></tr></table>")
    field = Catalyst::Mcp::ToolSchema.action_fields(model, :index).find { |item| item.field_name == :status }

    described_class.render_tokens(fragment)

    badge = fragment.at_css("td span.status-tag")
    expect(badge.text).to eq("DRAFT")
    expect(badge["class"]).to include(field.badge_class[:draft])
  end

  it "marks up badge fields inside nested_fields rows with the nested field name" do
    allow(described_class).to receive(:nested_field_objects).and_return([nested_field])

    result = described_class.tool_result(
      {"nested_fields" => {"constant_maps" => [{"status" => "In Progress"}]}},
      model
    )

    row = result.dig("nested_fields", "constant_maps", 0)
    expect(row["status"]).to eq("In Progress")
    expect(row.dig("display_values", "status")).to eq("[[badge:demo_form:constant_maps.status:In Progress]]")
  end

  it "builds a verbatim markdown table for each nested_fields collection" do
    allow(described_class).to receive(:nested_field_objects).and_return([nested_field])
    url = "https://admin.example.com/constant_maps/1"

    result = described_class.tool_result(
      {"nested_fields" => {"constant_maps" => [
        {"name" => "Alpha", "status" => "In Progress", "record_url" => url},
        {"name" => "Beta", "status" => nil, "record_url" => nil}
      ]}},
      model
    )

    table = result.dig("nested_tables", "constant_maps")
    expect(table).to include("| Name | Status |")
    expect(table).to include("|---|---|")
    expect(table).to include("| [Alpha](#{url}) | [[badge:demo_form:constant_maps.status:In Progress]] |")
    expect(table).to include("| Beta | — |")
  end

  it "keeps multiline nested values inside their markdown table cells" do
    allow(described_class).to receive(:nested_field_objects).and_return([nested_field])

    result = described_class.tool_result(
      {"nested_fields" => {"constant_maps" => [{"name" => "Alpha\nBeta", "status" => "In Progress"}]}},
      model
    )

    table = result.dig("nested_tables", "constant_maps")
    expect(table).to include("| Alpha<br>Beta |")
    expect(table.lines.count).to eq(3)
  end

  it "renders nested badge tokens using the nested field's badge class" do
    allow(described_class).to receive(:nested_field_objects).and_return([nested_field])
    fragment = Nokogiri::HTML.fragment("<td>[[badge:demo_form:constant_maps.status:Not Requested]]</td>")

    described_class.render_tokens(fragment)

    badge = fragment.at_css("td span.status-tag")
    expect(badge.text).to eq("NOT REQUESTED")
    expect(badge["class"]).to include("ct-badge-red")
  end

  it "normalizes 24-hour field formats to a single 12-hour time with AM/PM" do
    Current.user = double(time_zone: "Asia/Kolkata", timezone: nil)
    field = Catalyst::Models::Field.new(:created_at, field_type: :datetime, format: "%d %b, %Y %H:%M")
    allow(Catalyst::Mcp::ToolSchema).to receive(:action_fields).with(model, :index).and_return([field])
    allow(Catalyst::Mcp::ToolSchema).to receive(:action_fields).with(model, :show).and_return([])

    result = described_class.tool_result({"created_at" => "2026-12-09T00:30:00Z"}, model)

    expect(result.dig("display_values", "created_at")).to eq("09 Dec, 2026 06:00 AM")
  end

  it "does not fail a reply when a datetime token contains an invalid date" do
    fragment = Nokogiri::HTML.fragment("<p>[[datetime:demo_form:created_at:2026-99-99T99:99:99Z]]</p>")

    described_class.render_tokens(fragment)

    expect(fragment.text).to eq("Unavailable date")
  end

  it "does not interpret user-supplied HTML as markup while replacing tokens" do
    fragment = Nokogiri::HTML.fragment("<p>&lt;img src=x onerror=alert(1)&gt; [[badge:demo_form:status:draft]]</p>")

    described_class.render_tokens(fragment)

    expect(fragment.css("img")).to be_empty
    expect(fragment.text).to include("<img src=x onerror=alert(1)>")
  end
end

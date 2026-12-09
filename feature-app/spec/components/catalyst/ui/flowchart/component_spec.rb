require "rails_helper"

RSpec.describe Catalyst::UI::Flowchart::Component do
  let(:steps) do
    [{title: "Every day", subtitle: "Runs automatically", icon: "clock", tone: :warning, shape: :pill},
      {title: "Invoices", subtitle: ["Gets the list", "<script>"], tone: :info}]
  end

  def mermaid(**options) = described_class.new(steps:, **options).mermaid

  it "hands the Mermaid text to the flowchart controller" do
    render_inline(described_class.new(steps:))

    expect(page).to have_css(".ct-flowchart[data-controller='flowchart'][data-flowchart-src-value*='mermaid']")
    expect(page.find("pre.ct-flowchart__diagram", visible: :all).text(:all)).to start_with("flowchart LR")
    expect(page).to have_css(".ct-flowchart__error", text: "couldn't be drawn", visible: :all)
  end

  it "chains the steps with icons, tones, shapes and escaped text" do
    expect(mermaid).to include(
      'S0(["fa:fa-clock <b>Every day</b><br><small>Runs automatically</small>"])',
      'S1("<b>Invoices</b><br><small>Gets the list<br>&lt;script&gt;</small>")',
      "S0 e0@--> S1", "class S0 warning", "class S1 info", "e0@{ animate: true }"
    )
  end

  it "draws still edges top-down when asked" do
    result = mermaid(direction: "TD", animated: false)

    expect(result).to start_with("flowchart TD")
    expect(result).not_to include("animate")
  end

  it "leads raw Mermaid with the steps and keeps its direction" do
    result = mermaid(source: "flowchart TD\nA[Lists] --> B[Emails]")

    expect(result).to start_with("flowchart TD")
    expect(result).to include("S1 e1@--> A", "A[Lists] --> B[Emails]")
    expect(result.scan("flowchart").size).to eq(1)
  end

  it "rejects unknown tones, shapes, directions and step keys" do
    expect { mermaid(direction: "RL") }.to raise_error(ArgumentError, /direction/)
    expect { described_class.new(steps: [{title: "A", tone: :pink}]) }.to raise_error(ArgumentError, /tone/)
    expect { described_class.new(steps: [{title: "A", shape: :hexagon}]) }.to raise_error(ArgumentError, /shape/)
    expect { described_class.new(steps: [{title: "A", colour: "red"}]) }.to raise_error(ArgumentError, /unknown step keys/)
    expect { described_class.new(steps: [{subtitle: "no title"}]) }.to raise_error(ArgumentError, /title/)
    expect { described_class.new }.to raise_error(ArgumentError, /steps or source/)
  end
end

require "rails_helper"

RSpec.describe Catalyst::Model, "#actions with PaperTrail" do
  let(:model_names) { [] }

  after do
    model_names.each do |name|
      Catalyst::Model.delete_entity(name)
      %W[#{name}Controller #{name}Policy].each { |const| Catalyst.send(:remove_const, const) if Catalyst.const_defined?(const, false) }
      Catalyst.constants.grep(/\A#{name}Policy.+Scope\z/).each { |const| Catalyst.send(:remove_const, const) }
    end
  end

  def build_model(name, paper_trail:, &block)
    ar_class = Class.new(ApplicationRecord) do
      self.table_name = "constants"
      has_paper_trail if paper_trail
    end
    stub_const(name, ar_class)
    model_names << name
    Catalyst::Model.new(ar_class, &block)
  end

  it "sees has_paper_trail declared after the deferred catalyst block" do
    ar_class = Class.new(ApplicationRecord) { self.table_name = "constants" }
    stub_const("HistoryProbeDeferred", ar_class)
    model_names << "HistoryProbeDeferred"
    ar_class.class_eval do
      catalyst { actions only: %i[index show history] }
      has_paper_trail
    end

    Catalyst.initialize_pending_model(ar_class)

    action_names = Catalyst::Model.find_by(name: "HistoryProbeDeferred").available_actions.map(&:name)
    expect(action_names).to include("history")
  end

  it "drops history from the defaults when the model has no PaperTrail" do
    model = build_model("HistoryProbeDefault", paper_trail: false)

    expect(model.available_actions.map(&:name)).to include("index", "show")
    expect(model.available_actions.map(&:name)).not_to include("history")
  end

  it "keeps history in the defaults when the model has PaperTrail" do
    model = build_model("HistoryProbeTracked", paper_trail: true)

    expect(model.available_actions.map(&:name)).to include("history")
  end

  it "raises a clear error when history is requested explicitly without PaperTrail in development or test" do
    expect { build_model("HistoryProbeExplicit", paper_trail: false) { actions only: %i[index show history] } }
      .to raise_error(Catalyst::Error, /HistoryProbeExplicit lists :history.*has_paper_trail/)
  end

  it "drops an explicitly requested history action without PaperTrail and logs a warning in production" do
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
    allow(Rails.logger).to receive(:warn)

    model = build_model("HistoryProbeExplicitProduction", paper_trail: false) { actions only: %i[index show history] }

    expect(model.available_actions.map(&:name)).to contain_exactly("index", "show")
    expect(Rails.logger).to have_received(:warn).with(/HistoryProbeExplicitProduction lists :history.*has_paper_trail.*skipped/)
  end

  it "keeps an explicitly requested history action with PaperTrail" do
    model = build_model("HistoryProbeExplicitTracked", paper_trail: true) { actions only: %i[index show history] }

    expect(model.available_actions.map(&:name)).to contain_exactly("index", "show", "history")
  end
end

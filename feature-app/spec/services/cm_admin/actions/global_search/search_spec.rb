require "rails_helper"

RSpec.describe Catalyst::Actions::GlobalSearch::Search do
  let(:controller) { Catalyst::GlobalSearchController.new }
  let(:params) { ActionController::Parameters.new(q: "web") }
  let(:index_filter) { instance_double(Catalyst::Models::Filter, filter_type: :search) }
  let(:index_action) do
    instance_double(Catalyst::Models::Action, filters: [index_filter], scopes: [])
  end
  let(:cm_admin_model) do
    instance_double(
      Catalyst::Model,
      name: "Catalyst::WebhookEvent",
      route_key: "cm_webhook_events",
      formatted_name: "Webhook Event",
      ar_model: Catalyst::WebhookEvent,
      default_scopes: [],
      available_fields: {index: []},
      global_search_fields: [],
      icon_name: "fa-webhook",
      visible_on_sidebar: true
    )
  end

  before do
    allow(Catalyst.config).to receive(:global_search_models).and_return([Catalyst::WebhookEvent])
    allow(Catalyst.config).to receive(:cm_admin_models).and_return([cm_admin_model])
    allow(Catalyst.config).to receive(:sidebar).and_return([])
    allow(Catalyst::Model).to receive(:find_by).and_return(cm_admin_model)
    allow(Catalyst::Models::Action).to receive(:find_by).and_return(index_action)
    allow(Catalyst::Models::Filter).to receive(:cm_search_filter) { |_query, records, _filters| records }
    allow(Catalyst::Authorization).to receive(:allowed?).and_return(true)
    allow(Catalyst::Authorization).to receive(:policy_scope).and_return(Catalyst::WebhookEvent.all)
    allow(controller).to receive(:view_context).and_return(Object.new)
    allow(controller).to receive(:translate_name).and_return("Webhooks")
  end

  after do
    Current.reset
    Catalyst::Current.reset
  end

  def call
    described_class.new(action: nil, ar_model: nil, params:, controller:).call
  end

  it "returns matching records and model suggestions as a turbo stream" do
    event = Catalyst::WebhookEvent.create!(event_type: "Open", cm_service: :postmark)

    result = call
    stream = result.formats[:turbo_stream][:stream]

    expect(stream[:action]).to eq(:update)
    expect(stream[:target]).to eq("global_search_results")
    expect(stream[:partial]).to eq("catalyst/global_search/results")

    results = stream[:locals][:results]
    expect(results.size).to eq(1)
    expect(results.first[:model_name]).to eq("Webhook Events")
    expect(results.first[:order_index]).to eq(0)
    expect(results.first[:records]).to contain_exactly(
      include(
        title: "Webhook Event ##{event.id}",
        subtitle_fields: [],
        url: "#{Catalyst::Engine.mount_path}/cm_webhook_events/#{event.id}",
        icon: "fa-webhook"
      )
    )
    expect(stream[:locals][:model_suggestions]).to eq(
      [{model_name: "Webhooks", url: "#{Catalyst::Engine.mount_path}/cm_webhook_events", icon: "fa-webhook"}]
    )
  end

  it "omits models that are not searchable" do
    allow(Catalyst::Authorization).to receive(:allowed?).and_return(false)

    result = call
    stream = result.formats[:turbo_stream][:stream]

    expect(stream[:locals][:results]).to eq([])
    expect(stream[:locals][:model_suggestions]).to eq([])
  end
end
